#!/usr/bin/env bash
# verify-audit.sh — after a run, prove each gateway's per-request log/audit is COMPLETE.
# For EVERY selected gateway (not just nexus — the comparison must be fair): wait for
# its log table to DRAIN, then assert captured rows == the requests the generator sent.
#
# Why the drain wait: nexus's audit is ASYNC (gw→NATS→hub→PG, plus an on-disk spill
# spool replayed by a recovery sweeper), so querying the DB the instant the run ends
# UNDERCOUNTS — it's still flushing. We wait until the row count stops changing, then
# compare. clean.sh TRUNCATEd before the run, so the count is this run's.
#
# Each gateway's primary per-request log table comes from AUDIT_TABLE_<gw> in bench.env
# (nexus=traffic_event, bifrost=logs). Unset → that gateway is skipped. With
# NEXUS_AUDIT_BODIES=on it also checks the request/response bodies landed.
#
#   RUN_ID=<id> scripts/bench/verify-audit.sh     # defaults to the last run
set -euo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
load_env
if [ "${SKIP_VERIFY_AUDIT:-0}" = "1" ]; then
  inf "SKIP_VERIFY_AUDIT=1 — skipping audit completeness check"
  exit 0
fi
RUN_ID="${RUN_ID:-$(cat "$ROOT/${LOCAL_OUT:-results}/.last-run" 2>/dev/null || true)}"
[ -n "$RUN_ID" ] || die "set RUN_ID (the run to verify) — no ${LOCAL_OUT:-results}/.last-run found"
REMOTE_OUT="${REMOTE_OUT:-/var/log/perf-bench}"

int_or() { case "$1" in ''|*[!0-9]*) echo "$2";; *) echo "$1";; esac; }
# pg_count <gw> <table> : row count in <table> on that gateway's local PG (digits only).
pg_count() {
  on "$1" "PGPASSWORD='$PG_PASSWORD' psql -h localhost -U '$PG_USER' -d '$PG_DB' -tAc 'SELECT count(*) FROM \"$2\"' 2>/dev/null" 2>/dev/null | tr -dc '0-9'
}

inf "audit completeness — run $RUN_ID  (gateways: $GATEWAYS)"
rc=0
for gw in $GATEWAYS; do
  table="$(cfg AUDIT_TABLE "$gw")"
  if [ -z "$table" ]; then inf "  $gw: no AUDIT_TABLE — skipped (no per-request log table)"; continue; fi
  sent="$(int_or "$(on loadtest "cat $REMOTE_OUT/$RUN_ID/$gw/results-*.jsonl 2>/dev/null | wc -l" 2>/dev/null | tr -dc '0-9')" 0)"
  if [ "$sent" -le 0 ]; then warn "  $gw: no loadtest results at $REMOTE_OUT/$RUN_ID/$gw — skipped"; continue; fi
  # Drain: wait until the log table count stops growing (async flush + spill recovery).
  prev=-1; got=0
  for _ in $(seq 1 30); do
    got="$(int_or "$(pg_count "$gw" "$table")" -1)"
    { [ "$got" = "$prev" ] && [ "$got" -ge 0 ]; } && break
    inf "  $gw: $table draining ${prev/#-1/?}→$got (sent $sent)…"
    prev="$got"; sleep 10
  done
  got="$(int_or "$(pg_count "$gw" "$table")" 0)"
  pct=$(( sent > 0 ? 100 * got / sent : 0 ))
  if [ "$got" -ge "$sent" ]; then
    ok "  $gw: LOSSLESS — $table=$got ≥ sent=$sent (100%)"
  else
    warn "  $gw: INCOMPLETE — $table=$got of sent=$sent (${pct}%); $((sent - got)) missing"
    rc=1
  fi
  # Bodies (nexus + NEXUS_AUDIT_BODIES=on): the payload table must also be populated.
  if [ "$gw" = "nexus" ] && [ "${NEXUS_AUDIT_BODIES:-off}" = "on" ]; then
    pc="$(int_or "$(pg_count nexus traffic_event_payload)" 0)"
    if [ "$pc" -ge "$sent" ]; then ok "    bodies: traffic_event_payload=$pc ≥ sent=$sent"
    else warn "    bodies INCOMPLETE: traffic_event_payload=$pc of sent=$sent"; rc=1; fi
  fi
done
[ "$rc" = 0 ] && ok "audit completeness: every selected gateway captured 100%" \
              || warn "audit completeness: gaps above (a gateway that drops request logs is NOT lossless)"
exit "$rc"
