#!/usr/bin/env bash
# build-box.sh — build our OWN binaries from source on a THROWAWAY EC2 box, then delete it.
#
# WHY: the rig ships prebuilt binaries in artifacts/ (roles copy them; nothing compiles on the
# gateway boxes — a binding rule). A hand-built binary goes stale silently (the ABC rig once ran a
# pre-freshness-fix nexus → 71 RPS). So the benchmark report can PIN versions + commit hashes, we
# build the three binaries WE own from a pinned commit on a builder matched to
# the gateway boxes (c6i.4xlarge, Ice Lake / AVX512VBMI), collect artifacts, write SOURCE.lock, and
# terminate. "编完即删".
#
#   nexus-gateway       → nexus-ai-gateway (vectorscan), nexus-control-plane, nexus-hub,
#                         cp-ui-dist.zip (control-plane UI, Vite), db-migrate (Prisma schema+seed)
#   nexus-mock-provider → nexus-mock-provider   ·   nexus-loadtest → loadtest
# NOT built here: agentgateway (Rust upstream — ships prebuilt in artifacts/linux-amd64/, committed;
# its role copies it, like the other third-party gateways install themselves at provision time).
#
# ── libhs (Vectorscan): build ONCE, then reuse ────────────────────────────────────────────────
# The nexus scanner links libhs STATICALLY, built FAT_RUNTIME=OFF (a distro package is FAT_RUNTIME=ON
# → the hs_alloc_scratch IFUNC bug that silently disables the scanner; setup.sh's PII probe guards it).
# There is NO usable libhs distro package, so it must be compiled at least once — but NOT every build:
# if artifacts/vectorscan/libhs.a exists we just LINK it (the "installed" path). Only when it's absent
# do we compile libhs from source (needs ragel-from-source since AL2023 doesn't package it, + cmake +
# boost/pcre/sqlite-devel) and copy it back to artifacts/vectorscan/ for next time. ALL VALIDATED on a
# throwaway c6i.4xlarge 2026-07-03: hs_alloc_scratch symbols present, statically linked, runs (no SIGILL).
#
# AUTH: public https repos clone with no key. A PRIVATE git@ repo (e.g. NEXUS_REPO=git@github.com:
# itechchoice/abc-nexus-gateway.git for internal testing) clones via your forwarded ssh-agent — run
# `ssh-add <key-with-access>` before invoking. SOURCE.lock records which repo+commit was built.
#
# RUN (from a machine with the rig repo + AWS creds for the target account):
#   scripts/build-box.sh                       # build all three at main HEAD, pin the resolved SHAs
#   NEXUS_REF=v1.2.3 LOADTEST_REF=abc123 scripts/build-box.sh    # pin explicit refs
#   KEEP_BUILD_BOX=1 scripts/build-box.sh      # don't terminate (debug the build)
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
[ -f "$ROOT/deploy.env" ] && . "$ROOT/deploy.env"

# No manual env needed on the control box (or any box in the stack): STACK defaults to
# gw-bench and REGION auto-detects from this box's IMDS — the SAME convention as
# control-bootstrap.sh / control-ssh-setup.sh / gen-inventory.sh. build-box then discovers
# subnet/SG/AMI from the stack's running boxes. Set STACK=/REGION= (env or deploy.env)
# only for a non-default stack/region, or when running off a laptop (no IMDS → us-east-1).
STACK="${STACK:-gw-bench}"
if [ -z "${REGION:-}" ]; then
  _tok="$(curl -s -m 2 -X PUT 'http://169.254.169.254/latest/api/token' -H 'X-aws-ec2-metadata-token-ttl-seconds: 60' 2>/dev/null || true)"
  REGION="$(curl -s -m 2 ${_tok:+-H "X-aws-ec2-metadata-token: $_tok"} 'http://169.254.169.254/latest/meta-data/placement/region' 2>/dev/null || true)"
  [ -n "$REGION" ] && echo "→ region auto-detected from this box (IMDS): $REGION" >&2
fi
REGION="${REGION:-us-east-1}"
TYPE="${BUILD_TYPE:-c6i.4xlarge}"          # match the gateway boxes: Ice Lake → AVX512VBMI build runs there
NAME="${BUILD_NAME:-${STACK}-builder}"

# Reach the builder the SAME keyless way the rig reaches every other box (scripts/control-ssh-setup.sh):
# authorize YOUR ssh pubkey on it via user-data, then SSH with your own key — no rig .pem needed. Same
# key precedence as control-ssh-setup/gen-inventory (id_ed25519 > id_ecdsa > id_rsa). Only if you have
# no ssh key at all do we fall back to an EC2 key pair (KEY_NAME + its .pem).
OP_PUBKEY=""; OP_PRIVKEY=""
for c in id_ed25519 id_ecdsa id_rsa; do
  [ -f "$HOME/.ssh/$c.pub" ] && [ -f "$HOME/.ssh/$c" ] && { OP_PUBKEY="$(cat "$HOME/.ssh/$c.pub")"; OP_PRIVKEY="$HOME/.ssh/$c"; break; }
done
KEY_NAME="${KEY_NAME:-}"
KEY_FILE="${KEY_FILE:-${KEY_NAME:+$HOME/.ssh/${KEY_NAME}.pem}}"
[ -n "$OP_PUBKEY" ] || [ -n "$KEY_FILE" ] || { echo "no SSH key: need ~/.ssh/id_ed25519 (preferred) or KEY_NAME + its .pem" >&2; exit 1; }

NEXUS_REF="${NEXUS_REF:-main}"; MOCK_REF="${MOCK_REF:-main}"; LOADTEST_REF="${LOADTEST_REF:-main}"
VS_REF="${VS_REF:-vectorscan/5.4.11}"      # VectorCamp/vectorscan release (validated)

# Repo URLs are overridable — e.g. build nexus from a PRIVATE fork during internal testing, then
# point back at the public AlphaBitCore repos for the ABC deliverable. A git@ (SSH) URL clones via
# your ssh-agent over agent forwarding (add the key first: ssh-add <key>); public https needs nothing.
#   NEXUS_REPO=git@github.com:itechchoice/abc-nexus-gateway.git scripts/build-box.sh
NEXUS_REPO="${NEXUS_REPO:-https://github.com/AlphaBitCore/nexus-gateway.git}"
MOCK_REPO="${MOCK_REPO:-https://github.com/AlphaBitCore/nexus-mock-provider.git}"
LOADTEST_REPO="${LOADTEST_REPO:-https://github.com/AlphaBitCore/nexus-loadtest.git}"
VS_REPO="https://github.com/VectorCamp/vectorscan.git"

ART="$ROOT/artifacts/linux-amd64"
VSART="$ROOT/artifacts/vectorscan"         # cached libhs.a + headers (the "installed" libhs)
LOCK="$ROOT/artifacts/SOURCE.lock"
aws_() { aws --region "$REGION" "$@"; }
say() { printf '\033[1;34m»\033[0m %s\n' "$*"; }

# Fast-fail BEFORE spinning a builder: a git@ (private/SSH) repo needs a loaded ssh-agent so -A can
# forward a key to the builder for the clone. ssh-add -l is non-zero if there's no agent or no keys.
case "$NEXUS_REPO $MOCK_REPO $LOADTEST_REPO" in
  *git@*)
    ssh-add -l >/dev/null 2>&1 || { echo "✗ a git@ repo is set but no ssh-agent key is loaded — the private clone on the builder would fail." >&2
      echo "  eval \"\$(ssh-agent -s)\"; ssh-add ~/.ssh/id_rsa   # the key with repo access, then re-run" >&2; exit 1; } ;;
esac

read -r SUBNET SG AMI <<EOF
$(aws_ ec2 describe-instances \
  --filters "Name=tag:aws:cloudformation:stack-name,Values=$STACK" "Name=instance-state-name,Values=running" \
  --query 'Reservations[0].Instances[0].[SubnetId,SecurityGroups[0].GroupId,ImageId]' --output text)
EOF
[ -n "${SUBNET:-}" ] && [ "$SUBNET" != "None" ] || { echo "no running instance in stack '$STACK' to copy subnet/SG/AMI from"; exit 1; }
HAVE_LIBHS=0; [ -f "$VSART/libhs.a" ] && HAVE_LIBHS=1
say "builder → subnet=$SUBNET sg=$SG ami=$AMI type=$TYPE  (cached libhs: $([ $HAVE_LIBHS = 1 ] && echo yes || echo no — will compile once))"

# user-data authorizes YOUR pubkey on the builder (keyless SSH, like control-ssh-setup does for the
# rig boxes). ssh pubkeys carry no single quotes, so single-quoting is safe.
UD="$(mktemp)"
{
  echo '#!/bin/bash'; echo 'set -eux'; echo 'echo builder > /etc/gw-bench-role'
  if [ -n "$OP_PUBKEY" ]; then
    echo 'install -d -m 700 -o ec2-user -g ec2-user /home/ec2-user/.ssh'
    printf "echo '%s' >> /home/ec2-user/.ssh/authorized_keys\n" "$OP_PUBKEY"
    echo 'chown ec2-user:ec2-user /home/ec2-user/.ssh/authorized_keys; chmod 600 /home/ec2-user/.ssh/authorized_keys'
  fi
} > "$UD"
KEYNAMEOPT=(); [ -n "$KEY_NAME" ] && KEYNAMEOPT=(--key-name "$KEY_NAME")   # only if you gave an EC2 key pair
IDOPT=(-i "${OP_PRIVKEY:-$KEY_FILE}")   # SSH/scp identity: your own key (preferred) or the .pem fallback

# REUSE an already-running builder (from a prior KEEP/failure) instead of spinning a new one — saves
# the boot + toolchain reinstall while iterating. Left up on exit; terminate it yourself when done.
REUSED=0
IID="$(aws_ ec2 describe-instances --filters "Name=tag:Name,Values=$NAME" "Name=instance-state-name,Values=running" --query 'Reservations[0].Instances[0].InstanceId' --output text 2>/dev/null)"
if [ -n "$IID" ] && [ "$IID" != "None" ]; then
  REUSED=1; rm -f "$UD"; say "reusing running builder $IID (toolchain already there; terminate manually when done)"
else
  IID="$(aws_ ec2 run-instances \
    --image-id "$AMI" --instance-type "$TYPE" "${KEYNAMEOPT[@]}" \
    --subnet-id "$SUBNET" --security-group-ids "$SG" --associate-public-ip-address \
    --block-device-mappings '[{"DeviceName":"/dev/xvda","Ebs":{"VolumeType":"gp3","VolumeSize":60,"DeleteOnTermination":true}}]' \
    --user-data "file://$UD" \
    --tag-specifications "ResourceType=instance,Tags=[{Key=Name,Value=$NAME},{Key=Role,Value=builder}]" \
    --query 'Instances[0].InstanceId' --output text)"
  rm -f "$UD"
fi
# Terminate ONLY a freshly-created builder ON SUCCESS (cost discipline). A REUSED one is always left
# up (you own its lifecycle). On FAILURE keep it + print how to reach/terminate. KEEP_BUILD_BOX=1 keeps.
teardown() {
  local rc=$?
  local term="aws ec2 terminate-instances --region $REGION --instance-ids $IID"
  if [ "$REUSED" = 1 ]; then
    say "reused builder $IID left up. Terminate when done:  $term"
  elif [ "${KEEP_BUILD_BOX:-0}" = "1" ]; then
    say "KEEP_BUILD_BOX=1 — leaving builder $IID up (reused next run). Terminate when done:  $term"
  elif [ "$rc" -ne 0 ]; then
    say "build FAILED (rc=$rc) — LEAVING builder $IID up to inspect (reused next run):"
    [ -n "${PUB:-}" ] && say "  ssh ${IDOPT[*]} ec2-user@$PUB       # SSH in (build ran under ~; deps/logs are there)"
    say "  $term      # ← terminate it yourself when done"
  else
    say "terminating builder $IID …"; aws_ ec2 terminate-instances --instance-ids "$IID" >/dev/null 2>&1 || true
  fi
}
trap teardown EXIT
[ "$REUSED" = 1 ] || { say "launched $IID — waiting for running + sshd …"; aws_ ec2 wait instance-running --instance-ids "$IID"; }
PUB="$(aws_ ec2 describe-instances --instance-ids "$IID" --query 'Reservations[0].Instances[0].PublicIpAddress' --output text)"
# -A forwards your ssh-agent so a PRIVATE git@ clone on the builder authenticates with your key
# (add it first: `ssh-add <key>`). Harmless for public https repos.
SSH=(ssh -A "${IDOPT[@]}" -o StrictHostKeyChecking=no -o ConnectTimeout=10 -o BatchMode=yes ec2-user@"$PUB")
for _ in $(seq 1 40); do "${SSH[@]}" true 2>/dev/null && break; sleep 6; done

# If we have a cached libhs.a, ship it up so the box links it instead of compiling vectorscan.
if [ "$HAVE_LIBHS" = 1 ]; then
  "${SSH[@]}" "mkdir -p ~/vs/lib64 ~/vs/include/hs"
  scp "${IDOPT[@]}" -o StrictHostKeyChecking=no "$VSART/libhs.a" ec2-user@"$PUB":'~/vs/lib64/libhs.a' >/dev/null
  scp "${IDOPT[@]}" -o StrictHostKeyChecking=no -r "$VSART/include/." ec2-user@"$PUB":'~/vs/include/' >/dev/null
fi

say "building on $IID (nexus=$NEXUS_REF mock=$MOCK_REF loadtest=$LOADTEST_REF; libhs=$([ $HAVE_LIBHS = 1 ] && echo cached || echo compile $VS_REF)) …"
"${SSH[@]}" HAVE_LIBHS="$HAVE_LIBHS" NEXUS_REF="$NEXUS_REF" MOCK_REF="$MOCK_REF" LOADTEST_REF="$LOADTEST_REF" \
            VS_REF="$VS_REF" NEXUS_REPO="$NEXUS_REPO" MOCK_REPO="$MOCK_REPO" LOADTEST_REPO="$LOADTEST_REPO" VS_REPO="$VS_REPO" \
            bash -s <<'REMOTE'
set -euxo pipefail
export HOME=/home/ec2-user; cd "$HOME"

# ── toolchain. Go + Node (cp-ui Vite build) always; the libhs build-chain ONLY when compiling libhs. ──
sudo dnf -y groupinstall "Development Tools"
# NOT curl: AL2023 ships curl-minimal (provides the `curl` command we use); installing full curl
# conflicts with it. git/tar/which/zip are what we actually need.
sudo dnf -y install git tar which zip
sudo dnf -y install --allowerasing nodejs22 nodejs22-npm    # Node 20+ for the control-plane-ui build
GOV=$(curl -fsSL https://go.dev/VERSION?m=text | head -1)          # latest stable (go.work needs 1.25+)
curl -fsSL "https://go.dev/dl/${GOV}.linux-amd64.tar.gz" | sudo tar -C /usr/local -xz
export PATH=/usr/local/go/bin:$HOME/go/bin:$PATH; go version

rm -rf ~/src ~/out; mkdir -p ~/src ~/out; cd ~/src   # clean for a re-run on a reused builder
# Trust git hosts non-interactively; a git@ URL uses the forwarded ssh-agent (see -A above).
export GIT_SSH_COMMAND="ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null"
git clone --depth 1 --branch "$NEXUS_REF"    "$NEXUS_REPO"    nexus    2>/dev/null || git clone --depth 1 "$NEXUS_REPO" nexus
git clone --depth 1 --branch "$MOCK_REF"     "$MOCK_REPO"     mock     2>/dev/null || git clone --depth 1 "$MOCK_REPO" mock
git clone --depth 1 --branch "$LOADTEST_REF" "$LOADTEST_REPO" loadtest 2>/dev/null || git clone --depth 1 "$LOADTEST_REPO" loadtest
NEXUS_SHA=$(git -C nexus rev-parse HEAD); MOCK_SHA=$(git -C mock rev-parse HEAD); LOADTEST_SHA=$(git -C loadtest rev-parse HEAD)

# ── libhs: compile once (FAT_RUNTIME=OFF, AVX512VBMI) unless a cached one was uploaded ──────────
if [ "$HAVE_LIBHS" != 1 ]; then
  # ragel is NOT packaged for AL2023 → build 6.10 from source (the version hyperscan/vectorscan use).
  # sqlite-devel is required by vectorscan's cmake (its hsbench tool), even though libhs itself doesn't use it.
  sudo dnf -y install cmake boost-devel pcre-devel sqlite-devel python3
  if ! command -v ragel >/dev/null; then
    curl -fsSL https://www.colm.net/files/ragel/ragel-6.10.tar.gz | tar xz
    ( cd ragel-6.10 && ./configure --prefix=/usr/local && make -j"$(nproc)" && sudo make install )
  fi
  git clone --depth 1 --branch "$VS_REF" "$VS_REPO" vectorscan 2>/dev/null || git clone --depth 1 "$VS_REPO" vectorscan
  ( cd vectorscan && mkdir -p build && cd build \
    && cmake -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="$HOME/vs" \
             -DFAT_RUNTIME=OFF -DBUILD_AVX512VBMI=ON -DBUILD_SHARED_LIBS=OFF -DBUILD_EXAMPLES=OFF .. \
    && make -j"$(nproc)" hs && make install )
fi
LIBHS_A=$(find "$HOME/vs" -name libhs.a | head -1)
HS_ROOT="$HOME/vs"        # prefix: headers at $HS_ROOT/include/hs/*.h, lib at $HS_ROOT/lib64/libhs.a
                          # (same prefix whether compiled here or uploaded from the cache)

# ── loadtest (make build) · mock (make build-linux) — plain Go ──────────────────────────────────
( cd ~/src/loadtest && make build && cp loadtest ~/out/loadtest )
( cd ~/src/mock && make build-linux && cp bin/nexus-mock-provider ~/out/nexus-mock-provider )

# ── nexus: hub + control-plane plain (CGO off); ai-gateway WITH vectorscan (validated recipe) ───
cd ~/src/nexus
GOOS=linux GOARCH=amd64 CGO_ENABLED=0 make nexus-hub-build control-plane-build
cp dist/bin/nexus-hub/nexus-hub          ~/out/nexus-hub
cp dist/bin/control-plane/control-plane  ~/out/nexus-control-plane
# BOTH include dirs (<hs.h> and <hs/hs.h> both appear in the source); -lstdc++ (C++) AND -lm (libhs uses pow).
( cd packages/ai-gateway \
  && CGO_ENABLED=1 CGO_CFLAGS="-I${HS_ROOT}/include -I${HS_ROOT}/include/hs" CGO_LDFLAGS="${LIBHS_A} -lstdc++ -lm" \
     go build -tags "vectorscan vsstatic" -o ~/out/nexus-ai-gateway ./cmd/ai-gateway/ )
# Guard: fail loudly if vectorscan didn't actually link (a non-vectorscan fallback would pass setup.sh's gate as a lie).
n=$(strings ~/out/nexus-ai-gateway | grep -c hs_alloc_scratch); [ "$n" -gt 0 ] || { echo "FATAL: nexus-ai-gateway has NO vectorscan symbols (n=$n)"; exit 3; }
echo "vectorscan OK: hs_alloc_scratch symbols=$n"

# ── cp-ui (control-plane UI, Vite → dist/) + db-migrate tooling — nexus web/DB assets, same repo ──
# npm ci at the workspace root, then the repo's Vite build; zip dist/ (top-level dist/, matching what
# the nexus role unarchives). db-migrate is pure source (Prisma schema + seed) → copied verbatim.
( cd ~/src/nexus && npm ci && make control-plane-ui-build \
  && ( cd packages/control-plane-ui && zip -rq ~/out/cp-ui-dist.zip dist ) )
cp -r ~/src/nexus/tools/db-migrate ~/out/db-migrate

# stash libhs.a + headers so the caller can cache them; write the provenance manifest
mkdir -p ~/out/vectorscan; cp "$LIBHS_A" ~/out/vectorscan/libhs.a; cp -r "${HS_ROOT}/include" ~/out/vectorscan/
cat > ~/out/SOURCE.lock <<LOCK
# Built by scripts/build-box.sh — provenance for the benchmark report (pinned versions + commits).
builder             = $(uname -m) $(. /etc/os-release; echo $PRETTY_NAME)
go_version          = $(go version | awk '{print $3}')
libhs               = ${VS_REF} (FAT_RUNTIME=OFF, BUILD_AVX512VBMI=ON, static)  $([ "$HAVE_LIBHS" = 1 ] && echo '[from cache]' || echo '[compiled here]')
nexus-gateway       = ${NEXUS_SHA} (${NEXUS_REF})
nexus-mock-provider = ${MOCK_SHA} (${MOCK_REF})
nexus-loadtest      = ${LOADTEST_SHA} (${LOADTEST_REF})
LOCK
sha256sum ~/out/nexus-ai-gateway ~/out/nexus-hub ~/out/nexus-control-plane ~/out/nexus-mock-provider ~/out/loadtest >> ~/out/SOURCE.lock
ls -l ~/out
REMOTE

say "collecting artifacts → $ART, $VSART, $LOCK"
mkdir -p "$ART" "$VSART"
for b in nexus-ai-gateway nexus-control-plane nexus-hub nexus-mock-provider loadtest; do
  scp "${IDOPT[@]}" -o StrictHostKeyChecking=no ec2-user@"$PUB":"~/out/$b" "$ART/"
done
scp "${IDOPT[@]}" -o StrictHostKeyChecking=no ec2-user@"$PUB":'~/out/SOURCE.lock' "$LOCK"
# cp-ui-dist.zip + db-migrate (nexus web/DB assets, from source) → artifacts/ (gitignored, like the bins).
rm -rf "$ROOT/artifacts/db-migrate"
scp "${IDOPT[@]}" -o StrictHostKeyChecking=no    ec2-user@"$PUB":'~/out/cp-ui-dist.zip' "$ROOT/artifacts/cp-ui-dist.zip"
scp "${IDOPT[@]}" -o StrictHostKeyChecking=no -r ec2-user@"$PUB":'~/out/db-migrate'     "$ROOT/artifacts/db-migrate"
# Cache libhs.a + headers for next time (so future builds skip the vectorscan compile).
if [ "$HAVE_LIBHS" != 1 ]; then
  scp "${IDOPT[@]}" -o StrictHostKeyChecking=no -r ec2-user@"$PUB":'~/out/vectorscan/.' "$VSART/"
  say "cached libhs.a → $VSART (commit it so the next build links instead of compiling)"
fi
chmod +x "$ART"/nexus-ai-gateway "$ART"/nexus-control-plane "$ART"/nexus-hub "$ART"/nexus-mock-provider "$ART"/loadtest
say "done — artifacts refreshed from source. Provenance:"; cat "$LOCK"
say "re-sync onto the boxes:  cd ansible && ansible-playbook -i inventory.ini site.yml --tags nexus,mock,loadtest"
