#!/usr/bin/env bash
# verify-audit.sh — after a run, count how many per-request audit rows each gateway
# actually persisted. Audit is async (nexus flushes gw→NATS→PG), so we wait 2 minutes for
# it to settle, then count each gateway's log table and show it against the requests sent.
# That ratio is the point of the rig: nexus persists ~100%, a drop-by-default gateway far less.
#
#   RUN_ID=<id> scripts/bench/verify-audit.sh     # defaults to the last run
set -euo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
load_env

RUN_ID="${RUN_ID:-$(cat "$ROOT/$LOCAL_OUT/.last-run" 2>/dev/null || true)}"
[ -n "$RUN_ID" ] || die "set RUN_ID (the run to verify) — no $LOCAL_OUT/.last-run found"

int_or() { case "$1" in ''|*[!0-9]*) echo "$2";; *) echo "$1";; esac; }
# pg_count <gw> <table> : row count in <table> on that gateway's local PG (digits only).
pg_count() {
  on "$1" "PGPASSWORD='$PG_PASSWORD' psql -h localhost -U '$PG_USER' -d '$PG_DB' -tAc 'SELECT count(*) FROM \"$2\"' 2>/dev/null" 2>/dev/null | tr -dc '0-9'
}

inf "audit count — run $RUN_ID  (gateways: $GATEWAY) — waiting ${AUDIT_SETTLE_SECONDS}s for async audit to settle…"
sleep "$AUDIT_SETTLE_SECONDS"

for gw in $GATEWAY; do
  table="$(cfg AUDIT_TABLE "$gw")"
  [ -n "$table" ] || { inf "  $gw: no audit table — skipped"; continue; }
  sent="$(int_or "$(on loadtest "cat $REMOTE_OUT/$RUN_ID/$gw/results-*.jsonl 2>/dev/null | wc -l" 2>/dev/null | tr -dc '0-9')" 0)"
  got="$(int_or "$(pg_count "$gw" "$table")" 0)"
  pct=$(( sent > 0 ? 100 * got / sent : 0 ))
  ok "  $gw: $table = $got rows of $sent sent (${pct}%)"
done
