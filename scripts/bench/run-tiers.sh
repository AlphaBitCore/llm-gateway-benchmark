#!/usr/bin/env bash
# run-tiers.sh — benchmark ONE gateway across ALL prompt-size tiers, one report per run.
# Run from the control box (or anywhere that can SSH to the rig boxes). Each run is a full
# bench.sh cycle (clean→setup→restart→health→cooldown→run→verify-audit→report) with its own
# RUN_ID, so results/<run-id>/report.md is a standalone report.
#
#   GATEWAY=bifrost scripts/bench/run-tiers.sh
#   GATEWAY=nexus   scripts/bench/run-tiers.sh                 # full nexus matrix (see below)
#   GATEWAY=bifrost OPENLOOP_128=1 scripts/bench/run-tiers.sh
#   PROFILE_DIR=/my/profiles GATEWAY=bifrost scripts/bench/run-tiers.sh   # external profile dir
#                                                            (same-named tier files; default
#                                                             is the bundled bench/profiles/)
#
# Tiers (industry-standard shapes): 128 (NVIDIA/vLLM) routing-core · 550 (LLMPerf) chat ·
# 12.5k long-ctx — each in non-SSE (throughput) and SSE (TTFT) form = 6 tiers.
#
# nexus extra dimensions (the headline comparisons):
#   HOOKS  — content scanning. off vs on isolates the per-request scan cost.
#   BODIES — audit body capture. off=metadata only; on=store full request+response bodies
#            (the heaviest no-loss-audit case).
# For GATEWAY=nexus every tier is run across HOOKS×BODIES (default "off on" × "off on" =
# 4 combos/tier → 24 runs), RUN_ID suffixed -hooks<h>-bodies<b> so you can diff any pair.
# Other gateways have neither knob → 1 run/tier. Trim with e.g. BODIES=off (12 runs) or
# HOOKS=off BODIES=off (6 runs). This is a lot of wall-clock — that's expected.
set -uo pipefail
BENCH_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$BENCH_DIR/../.." && pwd)"

GW="${GATEWAY:-${1:-bifrost}}"

# Unattended by default: run-tiers drives many full cycles back-to-back, so don't block on
# each cycle's clean/preflight confirmation (set BENCH_ASSUME_YES=0 to be prompted). For a
# long run, launch it DETACHED so a dropped SSH doesn't SIGHUP-kill it midway:
#   nohup env GATEWAY=<gw> scripts/bench/run-tiers.sh > ~/<gw>-tiers.log 2>&1 &   # then: tail -f
export BENCH_ASSUME_YES="${BENCH_ASSUME_YES:-1}"

# Per-gateway dimensions ("_" sentinel = don't set that env / no axis). nexus gets both.
if [ "$GW" = "nexus" ]; then
  HOOKS="${HOOKS:-off on}"; BODIES="${BODIES:-off on}"
else
  HOOKS="${HOOKS:-_}";      BODIES="${BODIES:-_}"
fi

# NO IPs are hardcoded: bench.sh resolves every box's address from ansible/inventory.ini +
# ansible/host_targets.env, which scripts/gen-inventory.sh builds by QUERYING THE LIVE
# CLOUDFORMATION STACK. REGEN_INVENTORY=1 refreshes them first (reads STACK/KEY_FILE/REGION
# from deploy.env) — after a stop/start changed IPs. On the in-VPC control box gen-inventory
# auto-writes private IPs.
if [ "${REGEN_INVENTORY:-0}" = "1" ]; then
  [ -f "$ROOT/deploy.env" ] && . "$ROOT/deploy.env"
  "$ROOT/scripts/gen-inventory.sh" "${STACK:?set STACK in deploy.env}" \
    "${KEY_FILE:?set KEY_FILE in deploy.env}" "${REGION:-us-east-1}"
fi
[ -f "$ROOT/ansible/host_targets.env" ] || {
  echo "missing ansible/host_targets.env — run scripts/gen-inventory.sh first"
  echo "(it queries the CloudFormation stack for the box IPs; nothing is hardcoded)"; exit 1; }

# Closed-loop ramps. Small/mid tiers: high concurrency (routing-core, high RPS). Big tier
# (~12.5k / ~50KB): low concurrency — bandwidth-bound, knee ~200-400 VU, more just queues.
RAMP_SMALL="${RAMP_SMALL:-50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s}"
RAMP_BIG="${RAMP_BIG:-50:30s,100:30s,200:60s,400:60s,800:60s}"
OPEN_STAGES="${OPENLOOP_STAGES:-@10000:60s,@20000:60s,@40000:60s,@60000:60s}"

_one() {  # <run-id> <profile> <stages> <hooks|_> <bodies|_>
  local rid="$1" profile="$2" stages="$3" hk="$4" bd="$5"
  local args=(RUN_ID="$rid" GATEWAYS="$GW" PROFILE="$profile" STAGES="$stages")
  [ "$hk" != "_" ] && args+=(NEXUS_HOOKS="$hk")
  [ "$bd" != "_" ] && args+=(NEXUS_AUDIT_BODIES="$bd")
  echo
  echo "############################################################"
  echo "# RUN  $rid"
  echo "#      profile=$profile$([ "$hk" != _ ] && echo ", hooks=$hk")$([ "$bd" != _ ] && echo ", bodies=$bd")"
  echo "#      stages=$stages"
  echo "############################################################"
  env "${args[@]}" "$BENCH_DIR/bench.sh" \
    && echo ">> $rid done — results/$rid/report.md" \
    || echo "!! $rid reported errors (continuing — check results/$rid/console)"
}

run_tier() {  # <run-id-suffix> <profile> <stages> — fans out over HOOKS × BODIES
  local suffix="$1" profile="$2" stages="$3" hk bd rid c combos=()
  # Run the HOOKS×BODIES combos in RANDOM order. A fixed nested-loop order makes the inner
  # dimension (bodies) systematically the 2nd/warm run within each group, so its numbers ran
  # on an already-warm system — that's what inflated bodies-on (it always followed bodies-off).
  # Shuffling per tier removes that warm-up/ordering bias. Order varies per run by design.
  for hk in $HOOKS; do for bd in $BODIES; do combos+=("$hk:$bd"); done; done
  while IFS= read -r c; do
    hk="${c%:*}"; bd="${c#*:}"
    rid="${GW}-${suffix}"
    [ "$hk" != "_" ] && rid="${rid}-hooks${hk}"
    [ "$bd" != "_" ] && rid="${rid}-bodies${bd}"
    _one "$rid" "$profile" "$stages" "$hk" "$bd"
  done < <(printf '%s\n' "${combos[@]}" | shuf)
}

echo "=== benchmarking '$GW' — 6 tiers (128/550/12.5k × non-SSE/SSE)$([ "$HOOKS" != _ ] && echo " × hooks{$HOOKS}")$([ "$BODIES" != _ ] && echo " × bodies{$BODIES}") ==="

run_tier 128-nonstream nonstream-128 "$RAMP_SMALL"
run_tier 128-stream    stream-128    "$RAMP_SMALL"
run_tier 550-nonstream nonstream-550 "$RAMP_SMALL"
run_tier 550-stream    stream-550    "$RAMP_SMALL"
run_tier 12k-nonstream nonstream     "$RAMP_BIG"
run_tier 12k-stream    stream        "$RAMP_BIG"

if [ "${OPENLOOP_128:-0}" = "1" ]; then
  run_tier 128-nonstream-open nonstream-128 "$OPEN_STAGES"
  run_tier 128-stream-open    stream-128    "$OPEN_STAGES"
fi

echo
echo "=== all runs done — reports ==="
ls -1 "$ROOT"/results/${GW}-*/report.md 2>/dev/null || echo "(no reports found under results/${GW}-*)"
echo
if [ "$GW" = "nexus" ]; then
  echo "headline diffs (550 non-SSE):"
  echo "  hooks  off vs on: COMPARE=\"nexus-550-nonstream-hooksoff-bodiesoff nexus-550-nonstream-hookson-bodiesoff\" $BENCH_DIR/report.sh"
  echo "  bodies off vs on: COMPARE=\"nexus-550-nonstream-hooksoff-bodiesoff nexus-550-nonstream-hooksoff-bodieson\" $BENCH_DIR/report.sh"
else
  echo "compare tiers (non-SSE):"
  echo "  COMPARE=\"${GW}-128-nonstream ${GW}-550-nonstream ${GW}-12k-nonstream\" $BENCH_DIR/report.sh"
fi
echo
echo "REMINDER: per run, confirm the '$GW' box CPU in results/<run>/monitor/ — if RPS"
echo "plateaus while gateway CPU is idle, the bottleneck is the mock/generator/network/"
echo "bandwidth (esp. the 12k tier), NOT the gateway, and that point is not a gateway limit."
