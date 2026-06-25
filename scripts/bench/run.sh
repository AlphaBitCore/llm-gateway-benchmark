#!/usr/bin/env bash
# run.sh — drive the load generator on the loadtest box against each selected
# gateway's PRIVATE IP (same subnet, low latency), using the chosen profile and
# load stages. Results land on the loadtest box under REMOTE_OUT/<run-id>/<gw>/;
# report.sh pulls + summarizes them.
#
#   scripts/bench/run.sh            # one run-id, all GATEWAYS
#   RUN_ID=my-label scripts/bench/run.sh
set -euo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
load_env

RUN="${RUN_ID:-$(date +%Y%m%dT%H%M%SZ)}"
# PROFILE may be EITHER a bare name (resolved to <PROFILE_DIR>/<name>.json) OR a
# direct path to any external profile JSON. PROFILE_DIR (default the bundled
# bench/profiles) lets the whole tier suite point at an external directory.
PROFILE_DIR="${PROFILE_DIR:-$BENCH_DIR/profiles}"
if [ -f "${PROFILE:-}" ]; then
  profile_local="$PROFILE"                         # external path, used as-is
else
  profile_local="$PROFILE_DIR/${PROFILE:-nonstream}.json"
fi
[ -f "$profile_local" ] || die "profile not found: $profile_local (PROFILE='${PROFILE:-}', PROFILE_DIR='$PROFILE_DIR')"
# basename keeps the remote path slash-free whether PROFILE was a name or a path.
remote_profile="/tmp/bench-profile-$(basename "$profile_local")"

inf "run-id $RUN  profile=$PROFILE  stages=$STAGES  hooks=${NEXUS_HOOKS:-off}"
push loadtest "$profile_local" "$remote_profile"

for gw in $GATEWAYS; do
  priv="$(inv_priv "$gw")";  [ -n "$priv" ] || die "no private IP for $gw in inventory"
  port="$(gw_port "$gw")";   [ -n "$port" ] || die "PORT_$gw not set in bench.env"
  path="$(gw_path "$gw")"; model="$(gw_model "$gw")"
  vk="$(gw_auth "$gw")"; vk="${vk#Bearer }"   # --vk wants the bare token
  outdir="$REMOTE_OUT/$RUN/$gw"
  inf "  → $gw  http://$priv:$port$path  (model $model)"
  on loadtest "sudo mkdir -p $outdir && sudo chown \$(id -u):\$(id -g) $outdir && \
    /usr/local/bin/loadtest --config $remote_profile \
      --target 'http://$priv:$port$path' --model '$model' --vk '$vk' \
      --stages '$STAGES' --out $outdir 2>&1 | tee $outdir/console.txt" \
    && ok "  $gw run done" || warn "  $gw run reported errors (check console.txt)"
done

# remember the last run-id locally so report.sh can default to it
mkdir -p "$ROOT/${LOCAL_OUT:-results}"
echo "$RUN" > "$ROOT/${LOCAL_OUT:-results}/.last-run"
ok "run $RUN complete for: $GATEWAYS"
echo "$RUN"
