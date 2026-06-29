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

# pull a run's per-gateway dirs from the loadtest box → local. Retries: the data
# always persists on the box, but the streamed tar can hit a transient SSH hiccup
# right after a heavy run — so try a few times before giving up (re-running report.sh
# also recovers). Verifies a summary-*.json actually landed before declaring success.
pull_run() {
  local run="$1"; local dst="$base/$run" i
  # Already pulled? Use the local copy (e.g. COMPARE of an earlier run) — don't re-pull.
  ls "$dst"/*/summary-*.json >/dev/null 2>&1 && return 0
  mkdir -p "$dst"
  inf "pulling $run from loadtest box"
  for i in 1 2 3; do
    if on loadtest "cd '$REMOTE_OUT/$run' 2>/dev/null && tar czf - ." 2>/dev/null | tar xzf - -C "$dst" 2>/dev/null; then
      if ls "$dst"/*/summary-*.json >/dev/null 2>&1; then
        # Pulled OK → free the loadtest box's copy. The per-request JSONL spool is huge
        # (GBs per high-RPS run); without this it accumulates and fills the box's disk,
        # which fails later runs. The control box now holds the results.
        # sudo: run.sh creates these dirs with `sudo mkdir`, so they're root-owned and a plain
        # rm (as ec2-user) can't unlink them from the root-owned parent — leaving the GB-scale
        # JSONL to fill the loadtest box. ec2-user has passwordless sudo on the rig boxes.
        on loadtest "sudo rm -rf '$REMOTE_OUT/$run'" 2>/dev/null || warn "  couldn't free remote $REMOTE_OUT/$run (disk may fill)"
        return 0
      fi
    fi
    sleep 2
  done
  ls "$dst"/*/summary-*.json >/dev/null 2>&1 || warn "could not pull $run after retries (data is still on the box; re-run report.sh)"
}

# emit the per-stage table for one gateway dir as markdown rows.
# console columns after stripping '|' and '%':
#   1 stage 2 conc 3 dur 4 reqs 5 rps 6 ok 7 lat_p50 8 lat_p95 9 lat_p99
#   10 ttft_p50 11 ttft_p95 12 itl_p50 13 itl_p95
gw_table() {
  local dir="$1"
  local console; console="$(ls "$dir"/console.txt 2>/dev/null | head -1)"
  [ -f "$console" ] || { echo "_(no console output)_"; return; }
  echo "| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |"
  echo "|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|"
  awk '$1 ~ /^[0-9]+$/ {
        gsub(/\|/," "); gsub(/%/,"");
        printf "| %s | %s | %s | %s | %s | %s | %s | %s | %s | %s |\n",$1,$2,$4,$5,$6,$7,$8,$9,$10,$11 }' "$console"
}

# headline = the highest-concurrency (last) stage row: "rps ok% lat_p99 ttft_p95"
gw_peak() {
  local dir="$1"; local console; console="$(ls "$dir"/console.txt 2>/dev/null | head -1)"
  [ -f "$console" ] || { echo "- - - -"; return; }
  awk '$1 ~ /^[0-9]+$/ { gsub(/\|/," "); gsub(/%/,""); rps=$5; ok=$6; p99=$9; ttft=$11 } END { print rps, ok, p99, ttft }' "$console"
}

# generator-health validity gate: the loadtest summary JSON says whether the
# GENERATOR (not the gateway) was the bottleneck. FD/port exhaustion, generator
# errors, or dropped sink records => the numbers are invalid and must be re-run.
# prints: "OK <detail>" | "INVALID <reasons>" | "NODATA"
gw_health() {
  local dir="$1"
  local sj; sj="$(ls -t "$dir"/summary-*.json 2>/dev/null | head -1)"
  [ -f "$sj" ] || { echo "NODATA (no summary-*.json)"; return; }
  python3 - "$sj" <<'PY'
import json,sys
try:
    gh=json.load(open(sys.argv[1])).get("generator_health",{}) or {}
except Exception as e:
    print("NODATA (unreadable summary: %s)"%e); sys.exit()
fdw=(gh.get("fd_warning") or "").strip()
errs=gh.get("generator_errors") or {}
drop=gh.get("sink_dropped") or 0
bad=[]
if fdw: bad.append("fd_warning=%s"%fdw)
if errs: bad.append("generator_errors=%s"%json.dumps(errs))
if drop: bad.append("sink_dropped=%s"%drop)
print(("INVALID "+"; ".join(bad)) if bad else "OK (fd_limit=%s)"%gh.get("fd_limit","?"))
PY
}

pull_run "$RUN"
report="$base/$RUN/report.md"
any_invalid=0
{
  echo "# Benchmark report — \`$RUN\`"
  echo
  echo "- profile: \`${PROFILE}\`  ·  stages: \`${STAGES}\`  ·  nexus hooks: \`${NEXUS_HOOKS:-off}\`"
  echo "- gateways: \`${GATEWAY}\`"
  echo "- mock upstream: shared (id \`chatcmpl-mock\`); all gateways forward to it over the private subnet"
  echo "- **comparison metric: per-gateway TTFT** — the shared mock's upstream latency"
  echo "  is common to every gateway, so it cancels in the gateway-to-gateway TTFT delta."
  echo
  echo "## Generator health (data validity gate)"
  echo
  echo "If any row is INVALID the load generator (not the gateway) was the bottleneck —"
  echo "those numbers don't count; raise \`ulimit -n\` on the loadtest box and re-run."
  echo
  echo "| gateway | verdict |"
  echo "|---------|---------|"
  for gw in $GATEWAY; do
    h="$(gw_health "$base/$RUN/$gw")"
    case "$h" in INVALID*) any_invalid=1;; esac
    echo "| $gw | $h |"
  done
  echo
  echo "## Headline (peak stage)"
  echo
  echo "| gateway | rps | ok% | lat_p99 ms | ttft_p95 ms |"
  echo "|---------|----:|----:|-----------:|------------:|"
  for gw in $GATEWAY; do
    read -r rps ok p99 ttft <<< "$(gw_peak "$base/$RUN/$gw")"
    echo "| $gw | $rps | $ok | $p99 | $ttft |"
  done
  echo
  for gw in $GATEWAY; do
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
    read -r r1 o1 p1 t1 <<< "$(gw_peak "$base/$off/nexus")"
    read -r r2 o2 p2 t2 <<< "$(gw_peak "$base/$on_/nexus")"
    echo "| peak rps     | $r1 | $r2 |"
    echo "| ok%          | $o1 | $o2 |"
    echo "| lat_p99 ms   | $p1 | $p2 |"
    echo "| ttft_p95 ms  | $t1 | $t2 |"
    echo
    echo "_Hooks cost = the ttft_p95 delta (hooks-on − hooks-off); the shared mock cancels._"
  } >> "$report"
fi

ok "report → $report"
[ "$any_invalid" = 1 ] && warn "GENERATOR-HEALTH: at least one gateway's run is INVALID — re-run (see report)."
cat "$report"
