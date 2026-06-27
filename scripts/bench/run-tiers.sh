#!/usr/bin/env bash
# run-tiers.sh — benchmark ONE gateway across ALL prompt-size tiers, one report per run.
# Run from the control box (or anywhere that can SSH to the rig boxes). Each run is a full
# bench.sh cycle (clean→setup→restart→health→cooldown→run→verify-audit→report) with its own
# RUN_ID, so results/<run-id>/report.md is a standalone report.
#
#   GATEWAY=bifrost scripts/bench/run-tiers.sh
#   GATEWAY=nexus   scripts/bench/run-tiers.sh                 # full nexus matrix (see below)
#
# RUN_IDs are DETERMINISTIC (<gw>-<tier>[-hooks<h>-bodies<b>], no timestamp), and a cycle
# whose results/<run-id>/report.md already exists is SKIPPED (resume-after-interruption —
# see _one). So to run a FRESH round, first move the previous results aside, or every
# finished cycle is skipped and you keep the stale report:
#   mv results results.$(date +%Y%m%d-%H%M)    # archive, then re-run
#
# Tiers (industry-standard shapes): 128 (NVIDIA/vLLM) routing-core · 550 (LLMPerf) chat ·
# 12.5k long-ctx — each in non-SSE (throughput) and SSE (TTFT) form = 6 tiers.
#
# Per-gateway extra dimension (the headline content-scan comparison):
#   nexus: NEXUS_HOOKS off vs on — the 5 built-in content hooks. Isolates the per-request scan
#          cost. Every tier sweeps it (default "off on" → 2 combos/tier → 12 runs), RUN_ID
#          suffixed -hooks<h>. Full-body audit is HARDWIRED ON (NEXUS_AUDIT_BODIES=on, not a knob).
#   kong:  KONG_GUARD off vs on — the ai-prompt-guard plugin (regex content scan). Same axis/idea
#          as nexus hooks; every tier sweeps it (default "off on" → 12 runs), RUN_ID suffixed
#          -guard<g>. file-log audit + ai-rate-limiting-advanced stay ON both ways (kong's
#          always-on feature set), so guard off↔on isolates the scan cost alone.
# Other gateways have no extra axis → 1 run/tier (6). Wall-clock — expected.
set -uo pipefail
BENCH_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$BENCH_DIR/../.." && pwd)"

GW="${GATEWAY:-${1:-bifrost}}"

# Unattended by default: run-tiers drives many full cycles back-to-back, so don't block on
# each cycle's clean/preflight confirmation (set BENCH_ASSUME_YES=0 to be prompted). For a
# long run, launch it DETACHED so a dropped SSH doesn't SIGHUP-kill it midway:
#   nohup env GATEWAY=<gw> scripts/bench/run-tiers.sh > ~/<gw>-tiers.log 2>&1 &   # then: tail -f
export BENCH_ASSUME_YES="${BENCH_ASSUME_YES:-1}"

# Per-gateway dimensions ("_" sentinel = don't set that env / no axis). nexus sweeps hooks;
# kong sweeps guard (ai-prompt-guard off/on) — the same content-scan-cost axis as nexus hooks.
if [ "$GW" = "nexus" ]; then
  # hooks is the only swept axis; full-body audit is hardwired on (not a knob — see header).
  NEXUS_HOOKS="${NEXUS_HOOKS:-off on}"; NEXUS_AUDIT_BODIES="on"; KONG_GUARD="_"
elif [ "$GW" = "kong" ]; then
  # guard off/on isolates the ai-prompt-guard scan cost; file-log audit + rate-limiting stay
  # on both ways (kong's always-on feature set), mirroring nexus audit being on across hooks.
  KONG_GUARD="${KONG_GUARD:-off on}"; NEXUS_HOOKS="_"; NEXUS_AUDIT_BODIES="_"
else
  NEXUS_HOOKS="${NEXUS_HOOKS:-_}";      NEXUS_AUDIT_BODIES="${NEXUS_AUDIT_BODIES:-_}"; KONG_GUARD="_"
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
RAMP_SMALL="50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s"
RAMP_BIG="50:30s,100:30s,200:60s,400:60s,800:60s"

_one() {  # <run-id> <profile> <stages> <hooks|_> <bodies|_> <guard|_>
  local rid="$1" profile="$2" stages="$3" hk="$4" bd="$5" kg="$6"
  # Resume: skip a cycle that already has a report (so a re-run after an interruption picks up
  # where it left off instead of repeating finished cycles). Delete results/<rid> to force one.
  if [ -f "$ROOT/results/$rid/report.md" ]; then
    echo ">> $rid already done (results/$rid/report.md) — skip"
    return 0
  fi
  local args=(RUN_ID="$rid" GATEWAY="$GW" PROFILE="$profile" STAGES="$stages")
  [ "$hk" != "_" ] && args+=(NEXUS_HOOKS="$hk")
  [ "$bd" != "_" ] && args+=(NEXUS_AUDIT_BODIES="$bd")
  [ "$kg" != "_" ] && args+=(KONG_GUARD="$kg")
  echo
  echo "############################################################"
  echo "# RUN  $rid"
  echo "#      profile=$profile$([ "$hk" != _ ] && echo ", hooks=$hk")$([ "$bd" != _ ] && echo ", bodies=$bd")$([ "$kg" != _ ] && echo ", guard=$kg")"
  echo "#      stages=$stages"
  echo "############################################################"
  env "${args[@]}" "$BENCH_DIR/bench.sh" \
    && echo ">> $rid done — results/$rid/report.md" \
    || echo "!! $rid reported errors (continuing — check results/$rid/console)"
}

run_tier() {  # <run-id-suffix> <profile> <stages> — fans out over HOOKS × BODIES × GUARD
  local suffix="$1" profile="$2" stages="$3" hk bd kg rid c rest combos=()
  # Run the combos in RANDOM order. A fixed nested-loop order makes the inner dimension
  # systematically the 2nd/warm run within each group, so its numbers ran on an already-warm
  # system — that's what inflated bodies-on (it always followed bodies-off). Shuffling per tier
  # removes that warm-up/ordering bias. Order varies per run by design. (Each gateway sweeps at
  # most one real axis: nexus=hooks×bodies, kong=guard, others=none — the rest are "_".)
  for hk in $NEXUS_HOOKS; do for bd in $NEXUS_AUDIT_BODIES; do for kg in $KONG_GUARD; do
    combos+=("$hk:$bd:$kg"); done; done; done
  # Shuffle into an array, then iterate with a `for` — NOT `while read < <(shuf)`. _one runs
  # bench.sh, whose ssh calls read stdin; inside a while-read-from-process-substitution they
  # consume the loop's remaining combos, so only the FIRST combo of each tier ran (nexus did
  # 6/24, not 24). A for-loop over an array uses no stdin and is immune to that.
  local shuffled
  mapfile -t shuffled < <(printf '%s\n' "${combos[@]}" | shuf)
  for c in "${shuffled[@]}"; do
    hk="${c%%:*}"; rest="${c#*:}"; bd="${rest%:*}"; kg="${rest#*:}"
    rid="${GW}-${suffix}"
    [ "$hk" != "_" ] && rid="${rid}-hooks${hk}"
    [ "$bd" != "_" ] && rid="${rid}-bodies${bd}"
    [ "$kg" != "_" ] && rid="${rid}-guard${kg}"
    _one "$rid" "$profile" "$stages" "$hk" "$bd" "$kg"
  done
}

echo "=== benchmarking '$GW' — 6 tiers (128/550/12.5k × non-SSE/SSE)$([ "$NEXUS_HOOKS" != _ ] && echo " × hooks{$NEXUS_HOOKS}")$([ "$NEXUS_AUDIT_BODIES" != _ ] && echo " × bodies{$NEXUS_AUDIT_BODIES}")$([ "$KONG_GUARD" != _ ] && echo " × guard{$KONG_GUARD}") ==="

run_tier 128-nonstream nonstream-128 "$RAMP_SMALL"
run_tier 128-stream    stream-128    "$RAMP_SMALL"
run_tier 550-nonstream nonstream-550 "$RAMP_SMALL"
run_tier 550-stream    stream-550    "$RAMP_SMALL"
run_tier 12k-nonstream nonstream     "$RAMP_BIG"
run_tier 12k-stream    stream        "$RAMP_BIG"

echo
echo "=== all runs done — reports ==="
ls -1 "$ROOT"/results/${GW}-*/report.md 2>/dev/null || echo "(no reports found under results/${GW}-*)"
echo
if [ "$GW" = "nexus" ]; then
  echo "headline diffs (550 non-SSE):"
  echo "  hooks  off vs on: COMPARE=\"nexus-550-nonstream-hooksoff-bodiesoff nexus-550-nonstream-hookson-bodiesoff\" $BENCH_DIR/report.sh"
  echo "  bodies off vs on: COMPARE=\"nexus-550-nonstream-hooksoff-bodiesoff nexus-550-nonstream-hooksoff-bodieson\" $BENCH_DIR/report.sh"
elif [ "$GW" = "kong" ]; then
  echo "headline diff (550 non-SSE) — guard off vs on (ai-prompt-guard scan cost):"
  echo "  COMPARE=\"kong-550-nonstream-guardoff kong-550-nonstream-guardon\" $BENCH_DIR/report.sh"
else
  echo "compare tiers (non-SSE):"
  echo "  COMPARE=\"${GW}-128-nonstream ${GW}-550-nonstream ${GW}-12k-nonstream\" $BENCH_DIR/report.sh"
fi
echo
echo "REMINDER: per run, confirm the '$GW' box CPU in results/<run>/monitor/ — if RPS"
echo "plateaus while gateway CPU is idle, the bottleneck is the mock/generator/network/"
echo "bandwidth (esp. the 12k tier), NOT the gateway, and that point is not a gateway limit."
