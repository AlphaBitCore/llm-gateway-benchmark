#!/usr/bin/env bash
# control-ssh-setup.sh — give the control box passwordless SSH to every other rig box.
#
# Reuses an existing SSH key on the control box (ec2-user's ~/.ssh — preferring
# id_ed25519, then id_ecdsa, then id_rsa, then any other key pair that has a private
# half), and generates a fresh id_ed25519 only when the box has none. Appends that key's
# PUBLIC half to ec2-user's authorized_keys on every other box, and drops an
# ~/.ssh/config on the control box so `ssh nexus` / `ssh mock` … just
# work (by private IP, in-VPC). After this you `ssh` into the control box once and reach
# the gateway/mock/loadtest boxes with no -i pem.
#
# Runs entirely over SSM Run Command (every box has AmazonSSMManagedInstanceCore), so it
# needs NO inbound SSH to any box and copies NO private key anywhere — only the control
# box's own public key leaves the control box. The stack key pair's access is untouched
# (append-only), so pem login still works. Idempotent: re-running re-asserts the same key.
#
# This is the SSM-driven sibling of scripts/push-control-key.sh (which does the same via
# Ansible but must run ON the control box with the repo + pem + inventory present).
#
#   scripts/control-ssh-setup.sh
#   STACK=gw-bench REGION=us-east-1 scripts/control-ssh-setup.sh
#
# Persist across re-provisions: the printed public key, added to deploy.env's
# BENCH_SSH_PUBLIC_KEYS, makes `ansible-playbook site.yml` re-authorize it on fresh boxes.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
[ -f "$ROOT/deploy.env" ] && { set -a; . "$ROOT/deploy.env"; set +a; }
STACK="${STACK:-gw-bench}"
# REGION resolution order: explicit env / deploy.env → the control box's OWN region via IMDSv2 (this
# script runs ON the control box, which is always in the same region as its stack, so auto-detect
# beats a hardcoded default — itech is us-east-2, ABC is us-east-1) → us-east-1 last resort.
if [ -z "${REGION:-}" ]; then
  _tok="$(curl -s -m 2 -X PUT 'http://169.254.169.254/latest/api/token' -H 'X-aws-ec2-metadata-token-ttl-seconds: 60' 2>/dev/null || true)"
  REGION="$(curl -s -m 2 ${_tok:+-H "X-aws-ec2-metadata-token: $_tok"} 'http://169.254.169.254/latest/meta-data/placement/region' 2>/dev/null || true)"
  [ -n "$REGION" ] && echo "→ region auto-detected from this box (IMDS): $REGION" >&2
fi
REGION="${REGION:-us-east-1}"
aws_() { aws --region "$REGION" "$@"; }

# Run a shell script on an instance via SSM and echo its stdout. Base64-wrapped so the
# remote payload (which itself contains quotes) needs no JSON-escaping. Fails (non-zero)
# if the command does not reach Status=Success.
ssm_run() { # <instance-id> <script>
  local iid="$1" script="$2" b64 cid status
  b64="$(printf '%s' "$script" | base64 | tr -d '\n')"
  cid="$(aws_ ssm send-command --instance-ids "$iid" \
    --document-name AWS-RunShellScript \
    --parameters "commands=[\"echo $b64 | base64 -d | bash\"]" \
    --query 'Command.CommandId' --output text)"
  aws_ ssm wait command-executed --command-id "$cid" --instance-id "$iid" >/dev/null 2>&1 || true
  status="$(aws_ ssm get-command-invocation --command-id "$cid" --instance-id "$iid" --query 'Status' --output text)"
  aws_ ssm get-command-invocation --command-id "$cid" --instance-id "$iid" --query 'StandardOutputContent' --output text
  if [ "$status" != "Success" ]; then
    echo "✗ SSM command on $iid ended $status" >&2
    aws_ ssm get-command-invocation --command-id "$cid" --instance-id "$iid" --query 'StandardErrorContent' --output text >&2
    return 1
  fi
}

# Discover the rig's boxes: "role<TAB>instanceId<TAB>privateIp" per running box.
ROWS="$(aws_ ec2 describe-instances \
  --filters "Name=tag:aws:cloudformation:stack-name,Values=$STACK" "Name=instance-state-name,Values=running" \
  --query "Reservations[].Instances[].[Tags[?Key=='Role']|[0].Value,InstanceId,PrivateIpAddress]" \
  --output text)"
[ -n "$ROWS" ] || { echo "✗ no running '$STACK' boxes in region '$REGION' (account $(aws_ sts get-caller-identity --query Account --output text 2>/dev/null || echo '?'))." >&2
  echo "  → Wrong region? itech is us-east-2, ABC is us-east-1. Set it explicitly (or in deploy.env):" >&2
  echo "      STACK=$STACK REGION=<your-region> $0" >&2
  echo "  → Or the stack isn't deployed / boxes are stopped — check the AWS console." >&2
  exit 1; }

CONTROL_ID="$(echo "$ROWS" | awk '$1=="control"{print $2}')"
[ -n "$CONTROL_ID" ] || { echo "no box tagged Role=control in '$STACK' (deploy with DeployControl=true)" >&2; exit 1; }

# 1) pick the control box's SSH key — reuse an existing one (id_ed25519 > id_ecdsa >
#    id_rsa > first other *.pub that still has its private half), generating a fresh
#    id_ed25519 only when the box has no usable key at all. Read back the chosen key's
#    basename (for the ssh-config IdentityFile) and its public half (to authorize on
#    the other boxes).
echo "→ ensuring SSH key on control box ($CONTROL_ID)…"
KEYOUT="$(ssm_run "$CONTROL_ID" '
set -e
runuser -l ec2-user -c "
  mkdir -p ~/.ssh && chmod 700 ~/.ssh
  cd ~/.ssh
  key=
  for cand in id_ed25519 id_ecdsa id_rsa; do
    if [ -f \"\$cand\" ] && [ -f \"\$cand.pub\" ]; then key=\"\$cand\"; break; fi
  done
  if [ -z \"\$key\" ]; then
    for pub in *.pub; do
      [ -e \"\$pub\" ] || continue
      priv=\"\${pub%.pub}\"
      if [ -f \"\$priv\" ]; then key=\"\$priv\"; break; fi
    done
  fi
  if [ -z \"\$key\" ]; then
    ssh-keygen -t ed25519 -N \"\" -C gw-bench-control -f ~/.ssh/id_ed25519 >/dev/null
    key=id_ed25519
  fi
  echo \"KEYFILE=\$key\"
  cat \"\$key.pub\"
"')"
KEYFILE="$(printf '%s\n' "$KEYOUT" | sed -n 's/^KEYFILE=//p' | head -1)"
PUB="$(printf '%s\n' "$KEYOUT" | grep -m1 -E '^(ssh-|ecdsa-|sk-)')"
[ -n "$PUB" ] || { echo "✗ could not obtain control-box public key" >&2; exit 1; }
[ -n "$KEYFILE" ] || KEYFILE="id_ed25519"
echo "  control key:        ~/.ssh/$KEYFILE"
echo "  control public key: $PUB"

# 2) append that public key to ec2-user on every OTHER box (idempotent, append-only).
echo "$ROWS" | while IFS=$'\t' read -r role iid priv; do
  [ "$role" = "control" ] && continue
  [ -n "$iid" ] || continue
  printf '→ authorizing control key on %-9s (%s)… ' "$role" "$priv"
  ssm_run "$iid" "
set -e
runuser -l ec2-user -c '
  mkdir -p ~/.ssh && chmod 700 ~/.ssh
  touch ~/.ssh/authorized_keys && chmod 600 ~/.ssh/authorized_keys
  grep -qxF \"$PUB\" ~/.ssh/authorized_keys || echo \"$PUB\" >> ~/.ssh/authorized_keys
'" >/dev/null && echo "ok"
done

# 3) write ~/.ssh/config on the control box so `ssh <role>` resolves to the private IP.
echo "→ writing ~/.ssh/config on the control box (host aliases → private IPs)…"
CFG="# managed by scripts/control-ssh-setup.sh — host aliases for the $STACK rig boxes
Host *
  User ec2-user
  IdentityFile ~/.ssh/$KEYFILE
  StrictHostKeyChecking no
  UserKnownHostsFile /dev/null
"
while IFS=$'\t' read -r role iid priv; do
  [ "$role" = "control" ] && continue
  [ -n "$priv" ] || continue
  CFG="$CFG
Host $role
  HostName $priv
"
done <<< "$ROWS"
ssm_run "$CONTROL_ID" "
set -e
runuser -l ec2-user -c '
  mkdir -p ~/.ssh && chmod 700 ~/.ssh
  cat > ~/.ssh/config <<\"EOF\"
$CFG
EOF
  chmod 600 ~/.ssh/config
'" >/dev/null
echo "  done"

echo
echo "✓ control box can now reach the rig boxes with its own key. From the control box:"
echo "$ROWS" | awk '$1!="control"{printf "    ssh %-9s  # %s\n", $1, $3}'
echo
echo "Persist across re-provisions — add to deploy.env:"
echo "    BENCH_SSH_PUBLIC_KEYS=\"$PUB\""
