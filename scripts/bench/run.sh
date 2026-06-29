#!/usr/bin/env bash
# run.sh — drive the load generator on the loadtest box against each selected
# gateway's PRIVATE IP (same subnet, low latency), using the chosen profile and
# load stages. Results land on the loadtest box under REMOTE_OUT/<run-id>/<gw>/;
# report.sh pulls + summarizes them.
#
#   scripts/bench/run.sh            # one run-id, all GATEWAY
#   RUN_ID=my-label scripts/bench/run.sh
set -euo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
load_env

RUN="${RUN_ID:-$(date +%Y%m%dT%H%M%SZ)}"
# PROFILE is a bundled profile name → scripts/bench/profiles/<name>.json.
profile_local="$BENCH_DIR/profiles/${PROFILE}.json"
[ -f "$profile_local" ] || die "profile not found: $profile_local — PROFILE must be one of: nonstream-128 stream-128 nonstream-550 stream-550 nonstream stream"
remote_profile="/tmp/bench-profile-$(basename "$profile_local")"

inf "run-id $RUN  profile=$PROFILE  stages=$STAGES  hooks=${NEXUS_HOOKS:-off}"
push loadtest "$profile_local" "$remote_profile"

for gw in $GATEWAY; do
  priv="$(inv_priv "$gw")";  [ -n "$priv" ] || die "no private IP for $gw in inventory"
  port="$(gw_port "$gw")";   [ -n "$port" ] || die "PORT_$gw not set (unknown gateway '$gw'?)"
  path="$(gw_path "$gw")"; model="$(gw_model "$gw")"
  vk="$(gw_auth "$gw")"; vk="${vk#Bearer }"   # --vk wants the bare token
  outdir="$REMOTE_OUT/$RUN/$gw"
  # Per-gateway extra headers (mirrors health.sh). Portkey has no static config — it
  # picks the upstream from x-portkey-provider + x-portkey-custom-host on each request,
  # so a plain OpenAI request 400s without them. Needs loadtest's -header flag.
  hdr=""
  if [ "$gw" = "portkey" ]; then
    mock_priv="$(inv_priv mock)"
    hdr="--header 'x-portkey-provider: openai' --header 'x-portkey-custom-host: http://$mock_priv:${MOCK_PORT:-3062}/v1'"
  fi
  inf "  → $gw  http://$priv:$port$path  (model $model)"
  on loadtest "sudo mkdir -p $outdir && sudo chown \$(id -u):\$(id -g) $outdir && \
    /usr/local/bin/loadtest --config $remote_profile \
      --target 'http://$priv:$port$path' --model '$model' --vk '$vk' $hdr \
      --stages '$STAGES' --out $outdir 2>&1 | tee $outdir/console.txt" \
    && ok "  $gw run done" || warn "  $gw run reported errors (check console.txt)"
done

# remember the last run-id locally so report.sh can default to it
mkdir -p "$ROOT/${LOCAL_OUT:-results}"
echo "$RUN" > "$ROOT/${LOCAL_OUT:-results}/.last-run"
ok "run $RUN complete for: $GATEWAY"
echo "$RUN"
