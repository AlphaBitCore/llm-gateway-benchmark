#!/usr/bin/env bash
# bench.sh — one repeatable benchmark cycle end to end:
#   clean → setup (hooks) → restart → run (+monitor) → report
# Knobs default in lib.sh; override inline (GATEWAY/PROFILE/STAGES/…). Re-running reproduces the run.
#
#   scripts/bench/bench.sh
#   NEXUS_HOOKS=on scripts/bench/bench.sh        # override a knob for this cycle
#
# To compare nexus hooks-off vs hooks-on, run twice with different RUN_IDs:
#   RUN_ID=off NEXUS_HOOKS=off scripts/bench/bench.sh
#   RUN_ID=on  NEXUS_HOOKS=on  scripts/bench/bench.sh
#   COMPARE="off on" scripts/bench/report.sh
set -euo pipefail
HERE="$(dirname "${BASH_SOURCE[0]}")"
. "$HERE/lib.sh"; load_env

export RUN_ID="${RUN_ID:-$(date +%Y%m%dT%H%M%SZ)}"
inf "=== benchmark cycle $RUN_ID  (gateways='$GATEWAY', hooks=${NEXUS_HOOKS:-off}, profile=$PROFILE) ==="
inf "    stages: ${STAGES:-<profile default>}"

# Confirm the target account/region/boxes ONCE here (a cycle starts by wiping data),
# then run the sub-scripts non-interactively.
preflight
confirm "run a full benchmark cycle — clean.sh WIPES traffic data — on [$GATEWAY] above?" || die "aborted."
export BENCH_ASSUME_YES=1

bash "$HERE/clean.sh"      # wipe last round's traffic data + flush caches (verified)
bash "$HERE/setup.sh"
bash "$HERE/restart.sh"
bash "$HERE/health.sh"     # gate: every selected gateway must route to the mock first
bash "$HERE/cooldown.sh"   # ensure each box is truly idle/cool before measuring

# Monitor in the background for the run's duration, then run the load. The trap makes
# sure a failed/interrupted run.sh (set -e) does NOT orphan the monitor process.
MON_SECONDS="${MON_SECONDS:-220}" bash "$HERE/monitor.sh" &
mon_pid=$!
trap 'kill "$mon_pid" 2>/dev/null || true' EXIT
bash "$HERE/run.sh"
wait "$mon_pid" 2>/dev/null || true
trap - EXIT

# Prove each gateway's per-request audit/log is complete (drain then count == sent).
# Non-fatal: report the gaps but still write the perf report.
RUN_ID="$RUN_ID" bash "$HERE/verify-audit.sh" || warn "audit completeness check reported gaps (see above)"
bash "$HERE/report.sh"
ok "=== cycle $RUN_ID complete ==="
