#!/usr/bin/env bash
# tiebreak.sh — run N more rounds of a high-variance tier and place them beside the
# published v1/v2, so you can pick the tiebreaker value (the median across ALL rounds).
#
# Defaults to the nexus 550 non-streaming tier (hooks off + on) — the tier flagged
# ~13% round-to-round in benchmark-results-v2/REPORT.md, which the paper's reviewer
# asked for a round-3 tiebreaker on. Reuses bench.sh (same clean→setup→restart→health→
# cooldown→run→report cycle, same profile ladder), so the new rounds are directly
# comparable to the archived v1/v2. Nothing here touches the paper — it just prints the
# per-round values + median so you (or James) fill footnote 1 / Tables 3,4,6 / §4.1.
#
# Zero config on the control box (bench.sh reads the rig from the inventory). Override:
#   REPEAT=3 HOOKS="off on" scripts/bench/tiebreak.sh     # 3 fresh rounds each posture (default)
#   HOOKS=off scripts/bench/tiebreak.sh                   # only the noisy hooks-off posture (faster)
#   GATEWAY=nexus PROFILE=nonstream-550 ROUND=r3 scripts/bench/tiebreak.sh
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"; ROOT="$(cd "$HERE/../.." && pwd)"; cd "$ROOT"

GATEWAY="${GATEWAY:-nexus}"
PROFILE="${PROFILE:-nonstream-550}"     # the noisy tier; ladder comes from the profile (== v1/v2)
HOOKS="${HOOKS:-off on}"                # nexus scenario; the ~13% one is hooks-OFF
ROUND="${ROUND:-r3}"
REPEAT="${REPEAT:-3}"                   # fresh rounds per posture (v1+v2 already give 2 more points)
BODIES="${NEXUS_AUDIT_BODIES:-on}"
V2="${V2DIR:-$ROOT/benchmark-results-v2}"

# Tier-aware ladder — IDENTICAL to run-tiers.sh (what actually produced v1/v2). WITHOUT
# this, bench.sh falls back to lib.sh's short default (…800:60s, no c1200/c1600), so the
# peak stage lands at a different concurrency than v1/v2 and the rounds are NOT comparable.
RAMP_SMALL="50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s"   # 128 / 550 tiers
RAMP_BIG="50:30s,100:30s,200:60s,400:60s,800:60s"                        # 12k tier (bandwidth-bound)
case "$PROFILE" in
  *-128|*-550)      STAGES="${STAGES:-$RAMP_SMALL}" ;;
  nonstream|stream) STAGES="${STAGES:-$RAMP_BIG}" ;;    # 12k profiles have no size suffix
  *)                STAGES="${STAGES:-$RAMP_SMALL}" ;;
esac
export STAGES

# Archived tier-dir name under benchmark-results-v2/<v1|v2>/<gw>/ (nexus carries hooks/bodies).
size="${PROFILE#*nonstream-}"; [ "$size" = "$PROFILE" ] && size="12k"   # bare "nonstream" == 12k
tierdir() { echo "${GATEWAY}-${size}-nonstream-hooks${1}-bodies${BODIES}"; }
# peak "rps ok%" from a report.md's "## Headline (peak stage)" row for this gateway
peak() { awk -v g="$GATEWAY" '/## Headline/{h=1} h && $0 ~ "^\\| "g" \\|" {gsub(/ /,"");split($0,a,"|");print a[3]" "a[4];exit}' "$1" 2>/dev/null; }
# median of the numbers on stdin (odd → middle; even → mean of the two middles)
median() { grep -E '^[0-9]' | sort -n | awk '{v[NR]=$1} END{ if(!NR){print"?";exit} if(NR%2){print v[(NR+1)/2]} else {printf "%.1f\n",(v[NR/2]+v[NR/2+1])/2} }'; }

# ---- run the fresh rounds ----
for HK in $HOOKS; do
  for i in $(seq 1 "$REPEAT"); do
    RUN_ID="${GATEWAY}-${PROFILE}-hooks${HK}-${ROUND}-${i}"
    rm -rf "$ROOT/results/$RUN_ID"      # data hygiene: no stale residual under this deterministic RUN_ID
    echo "▶ ${ROUND} round $i/$REPEAT: $GATEWAY $PROFILE hooks=$HK  (RUN_ID=$RUN_ID)"
    BENCH_ASSUME_YES=1 RUN_ID="$RUN_ID" GATEWAY="$GATEWAY" PROFILE="$PROFILE" \
      NEXUS_HOOKS="$HK" NEXUS_AUDIT_BODIES="$BODIES" "$HERE/bench.sh"
  done
done

# ---- summarize: v1, v2, and each fresh round, then the median across all ----
echo; echo "===== $GATEWAY $PROFILE tiebreaker — peak RPS · ok%  (median across all rounds) ====="
for HK in $HOOKS; do
  d="$(tierdir "$HK")"
  echo "--- hooks-$HK ---"
  vals=""
  add() { local lbl="$1" f="$2" p; p="$(peak "$f")"; printf "  %-7s : %s\n" "$lbl" "${p:-–}"; vals="$vals${p%% *}
"; }
  add v1 "$V2/v1/$GATEWAY/$d/report.md"
  add v2 "$V2/v2/$GATEWAY/$d/report.md"
  for i in $(seq 1 "$REPEAT"); do
    add "${ROUND}-$i" "$ROOT/results/${GATEWAY}-${PROFILE}-hooks${HK}-${ROUND}-${i}/report.md"
  done
  echo "  median  : $(printf '%s' "$vals" | median)  → publish"
done
echo
echo "Cross-check every round's ok% is 100. median is the value for footnote 1 / Tables 3,4,6 / §4.1."