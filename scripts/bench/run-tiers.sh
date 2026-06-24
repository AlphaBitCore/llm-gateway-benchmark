#!/usr/bin/env bash
# run-tiers.sh — benchmark ONE gateway across ALL prompt-size tiers, one report per tier.
# Run from the control box (or anywhere that can SSH to the rig boxes). Each tier runs a
# full bench.sh cycle (clean→setup→restart→health→cooldown→run→verify-audit→report) with
# its own RUN_ID, so results/<gw>-<tier>/report.md is a standalone per-tier report.
#
#   GATEWAY=bifrost scripts/bench/run-tiers.sh
#   GATEWAY=nexus   scripts/bench/run-tiers.sh            # later, for the comparison
#   GATEWAY=bifrost OPENLOOP_128=1 scripts/bench/run-tiers.sh   # add open-loop sweep at 128
#
# Tiers (sizes follow the industry-standard shapes):
#   128 (NVIDIA/vLLM) routing-core overhead · 550 (LLMPerf) realistic chat · 12.5k long-ctx
# each in non-SSE (throughput) and SSE (TTFT) form.
set -uo pipefail
BENCH_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$BENCH_DIR/../.." && pwd)"

GW="${GATEWAY:-${1:-bifrost}}"

# NO IPs are hardcoded: bench.sh resolves every box's address from ansible/inventory.ini
# + ansible/host_targets.env, which scripts/gen-inventory.sh builds by QUERYING THE LIVE
# CLOUDFORMATION STACK (ec2 describe-instances). Set REGEN_INVENTORY=1 to refresh them
# first (reads STACK/KEY_FILE/REGION from deploy.env) — do this after a stop/start changed
# the IPs. On the in-VPC control box gen-inventory auto-writes private IPs.
if [ "${REGEN_INVENTORY:-0}" = "1" ]; then
  [ -f "$ROOT/deploy.env" ] && . "$ROOT/deploy.env"
  "$ROOT/scripts/gen-inventory.sh" "${STACK:?set STACK in deploy.env}" \
    "${KEY_FILE:?set KEY_FILE in deploy.env}" "${REGION:-us-east-1}"
fi
[ -f "$ROOT/ansible/host_targets.env" ] || {
  echo "missing ansible/host_targets.env — run scripts/gen-inventory.sh first"
  echo "(it queries the CloudFormation stack for the box IPs; nothing is hardcoded)"; exit 1; }

# Closed-loop ramps. Small/mid tiers: high concurrency (routing-core, high RPS). Big tier
# (~12.5k / ~50KB): low concurrency — it's bandwidth-bound, the knee is ~200-400 VU and
# higher concurrency just queues. Override RAMP_SMALL / RAMP_BIG to taste.
RAMP_SMALL="${RAMP_SMALL:-50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s}"
RAMP_BIG="${RAMP_BIG:-50:30s,100:30s,200:60s,400:60s,800:60s}"
OPEN_STAGES="${OPENLOOP_STAGES:-@10000:60s,@20000:60s,@40000:60s,@60000:60s}"

run_tier() {  # <run-id-suffix> <profile> <stages>
  local rid="${GW}-$1" profile="$2" stages="$3"
  echo
  echo "############################################################"
  echo "# TIER  $rid   (profile=$profile)"
  echo "#       stages=$stages"
  echo "############################################################"
  RUN_ID="$rid" GATEWAYS="$GW" PROFILE="$profile" STAGES="$stages" "$BENCH_DIR/bench.sh" \
    && echo ">> $rid done — results/$rid/report.md" \
    || echo "!! $rid reported errors (continuing to next tier — check results/$rid/console)"
}

echo "=== benchmarking '$GW' across all tiers — one report per tier ==="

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
echo "=== all tiers done — per-tier reports ==="
ls -1 "$ROOT"/results/${GW}-*/report.md 2>/dev/null || echo "(no reports found under results/${GW}-*)"
echo
echo "read one:    cat $ROOT/results/${GW}-550-nonstream/report.md"
echo "compare (non-SSE): COMPARE=\"${GW}-128-nonstream ${GW}-550-nonstream ${GW}-12k-nonstream\" $BENCH_DIR/report.sh"
echo
echo "REMINDER: for each tier confirm the '$GW' box CPU in results/<run>/monitor/ — if RPS"
echo "plateaus while gateway CPU is idle, the bottleneck is the mock/generator/network/"
echo "bandwidth (esp. the 12k tier), NOT the gateway, and that point is not a gateway limit."
