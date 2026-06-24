#!/usr/bin/env bash
# bench.sh — one repeatable benchmark cycle end to end:
#   clean → setup (hooks) → restart → run (+monitor) → report
# All knobs come from bench.env. Re-running reproduces the run.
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
inf "=== benchmark cycle $RUN_ID  (hooks=${NEXUS_HOOKS:-off}, profile=$PROFILE) ==="

bash "$HERE/clean.sh"      # wipe last round's traffic data + flush caches (verified)
bash "$HERE/setup.sh"
bash "$HERE/restart.sh"
bash "$HERE/health.sh"     # gate: every selected gateway must route to the mock first
bash "$HERE/cooldown.sh"   # ensure each box is truly idle/cool before measuring

# monitor in the background for the duration of the run, then run the load.
MON_SECONDS="${MON_SECONDS:-220}" bash "$HERE/monitor.sh" &
mon_pid=$!
bash "$HERE/run.sh"
wait "$mon_pid" 2>/dev/null || true

bash "$HERE/report.sh"
ok "=== cycle $RUN_ID complete ==="
