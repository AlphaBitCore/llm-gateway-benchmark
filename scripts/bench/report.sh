#!/usr/bin/env bash
# report.sh — pull a run's results off the loadtest box and render a markdown
# report: per-gateway, per-stage RPS + ok% + latency percentiles (parsed from
# the loadtest console table, which is the authoritative client-side summary).
#
#   scripts/bench/report.sh                     # the last run
#   RUN_ID=<id> scripts/bench/report.sh
#   COMPARE="<run-hooks-off> <run-hooks-on>" scripts/bench/report.sh   # nexus delta
set -euo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
load_env

RUN="${RUN_ID:-$(cat "$ROOT/${LOCAL_OUT:-results}/.last-run" 2>/dev/null || true)}"
[ -n "$RUN" ] || die "no run-id (set RUN_ID or run run.sh first)"
base="$ROOT/${LOCAL_OUT:-results}"

# pull a run's per-gateway dirs from the loadtest box → local
pull_run() {
  local run="$1"; local dst="$base/$run"
  mkdir -p "$dst"
  inf "pulling $run from loadtest box"
  on loadtest "cd '$REMOTE_OUT/$run' 2>/dev/null && tar czf - ." 2>/dev/null | tar xzf - -C "$dst" 2>/dev/null \
    || warn "could not pull $run (already local?)"
}

# emit the per-stage table for one gateway dir as markdown rows
gw_table() {
  local dir="$1"
  local console; console="$(ls "$dir"/console.txt 2>/dev/null | head -1)"
  [ -f "$console" ] || { echo "_(no console output)_"; return; }
  echo "| stage | conc | reqs | rps | ok% | p50 ms | p95 ms | p99 ms |"
  echo "|------:|-----:|-----:|----:|----:|-------:|-------:|-------:|"
  # data rows start with an integer stage index; strip the '|' separators + '%'
  awk '$1 ~ /^[0-9]+$/ {
        gsub(/\|/," "); gsub(/%/,"");
        printf "| %s | %s | %s | %s | %s | %s | %s | %s |\n",$1,$2,$4,$5,$6,$7,$8,$9 }' "$console"
}

# headline = the highest-concurrency (last) stage row: "rps ok% p99"
gw_peak() {
  local dir="$1"; local console; console="$(ls "$dir"/console.txt 2>/dev/null | head -1)"
  [ -f "$console" ] || { echo "- - -"; return; }
  awk '$1 ~ /^[0-9]+$/ { gsub(/\|/," "); gsub(/%/,""); rps=$5; ok=$6; p99=$9 } END { print rps, ok, p99 }' "$console"
}

pull_run "$RUN"
report="$base/$RUN/report.md"
{
  echo "# Benchmark report — \`$RUN\`"
  echo
  echo "- profile: \`${PROFILE}\`  ·  stages: \`${STAGES}\`  ·  nexus hooks: \`${NEXUS_HOOKS:-off}\`"
  echo "- gateways: \`${GATEWAYS}\`"
  echo "- mock upstream: shared (id \`chatcmpl-llm-mock\`); all gateways forward to it over the private subnet"
  echo
  echo "## Headline (peak stage)"
  echo
  echo "| gateway | rps | ok% | p99 ms |"
  echo "|---------|----:|----:|-------:|"
  for gw in $GATEWAYS; do
    read -r rps ok p99 <<< "$(gw_peak "$base/$RUN/$gw")"
    echo "| $gw | $rps | $ok | $p99 |"
  done
  echo
  for gw in $GATEWAYS; do
    echo "## $gw"
    echo
    gw_table "$base/$RUN/$gw"
    echo
  done
} > "$report"

# optional nexus hooks-off vs hooks-on comparison across two runs
if [ -n "${COMPARE:-}" ]; then
  set -- $COMPARE; off="$1"; on_="$2"
  pull_run "$off"; pull_run "$on_"
  {
    echo "## Nexus: hooks-off vs hooks-on"
    echo
    echo "| metric | hooks-off (\`$off\`) | hooks-on (\`$on_\`) |"
    echo "|--------|------------------:|-----------------:|"
    read -r r1 o1 p1 <<< "$(gw_peak "$base/$off/nexus")"
    read -r r2 o2 p2 <<< "$(gw_peak "$base/$on_/nexus")"
    echo "| peak rps | $r1 | $r2 |"
    echo "| ok%      | $o1 | $o2 |"
    echo "| p99 ms   | $p1 | $p2 |"
  } >> "$report"
fi

ok "report → $report"
cat "$report"
