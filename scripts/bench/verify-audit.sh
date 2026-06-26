#!/usr/bin/env bash
# verify-audit.sh — after a run, ACCOUNT for every audit event (prove nothing was dropped).
#
# At tens of millions of records / high RPS the async audit cannot all land in PostgreSQL
# right away, so a bare "PG has 36% of sent" reads like loss when it isn't. For nexus we
# instead prove it two independent ways:
#
#   1. The gw's OWN counters (from its token-gated /metrics): the audit writer reports
#      `dropped` and `recovery_poisoned`. Both 0 ⇒ the source dropped nothing. (Prometheus
#      omits a zero counter that never fired, so "metric absent" == 0.)
#   2. Conservation — every event is somewhere in the pipeline:
#        sent ≈ PG (landed) + NATS JetStream backlog (enqueued, not yet written to PG)
#                          + on-disk spill (gw overflow awaiting recovery = spilled-reingested)
#                          + gw in-heap queue (≤10k, ≈0 once load has stopped)
#      PG + NATS + spill ≈ sent ⇒ every event is persisted or DURABLY QUEUED, none lost.
#
# All values are read in ONE ssh round-trip so they're sampled near-simultaneously (the
# pipeline keeps draining, so reads taken seconds apart skew); a few-thousand residual out
# of millions is in-flight / sampling skew, not loss.
#
# Best-effort gateways (e.g. bifrost) have no durable queue, so their PG shortfall is their
# real by-design drop — that contrast is the point of the rig, reported plainly.
#
#   RUN_ID=<id> scripts/bench/verify-audit.sh     # defaults to the last run
set -euo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
load_env

RUN_ID="${RUN_ID:-$(cat "$ROOT/$LOCAL_OUT/.last-run" 2>/dev/null || true)}"
[ -n "$RUN_ID" ] || die "set RUN_ID (the run to verify) — no $LOCAL_OUT/.last-run found"

int_or() { case "$1" in ''|*[!0-9]*) echo "$2";; *) echo "$1";; esac; }
pg_count() {
  on "$1" "PGPASSWORD='$PG_PASSWORD' psql -h localhost -U '$PG_USER' -d '$PG_DB' -tAc 'SELECT count(*) FROM \"$2\"' 2>/dev/null" 2>/dev/null | tr -dc '0-9'
}

# One round-trip → "pg nats enq drop pois spilled reingested" (NATS field is 'x' on failure).
# /metrics is gated by INTERNAL_SERVICE_TOKEN; counters carry the 'nexus_' namespace. Counter
# values can be in float/scientific form, so coerce with awk %.0f.
read_nexus_accounting() {
  on nexus "
    tok=\$(sudo grep -E '^INTERNAL_SERVICE_TOKEN=' /etc/nexus/secrets.env 2>/dev/null | cut -d= -f2)
    m=\$(curl -s -m 8 -H \"Authorization: Bearer \$tok\" http://127.0.0.1:3050/metrics 2>/dev/null)
    val() { printf '%s\n' \"\$m\" | awk -v k=\"\$1\" '\$1==k{printf \"%.0f\",\$2; f=1} END{if(!f)print 0}'; }
    pg=\$(PGPASSWORD='$PG_PASSWORD' psql -h localhost -U '$PG_USER' -d '$PG_DB' -tAc 'SELECT count(*) FROM traffic_event' 2>/dev/null | tr -dc 0-9)
    nats=\$(/usr/local/bin/nats consumer info NEXUS_EVENTS hub-db-writer__nexus_event_ai-traffic --json 2>/dev/null | jq -r '((.num_pending // 0)+(.num_ack_pending // 0))' 2>/dev/null | tr -dc 0-9)
    echo \"\${pg:-0} \${nats:-x} \$(val nexus_audit_mq_enqueue_total) \$(val nexus_audit_mq_dropped_total) \$(val nexus_audit_mq_recovery_poisoned_total) \$(val nexus_audit_mq_spilled_total) \$(val nexus_audit_mq_reingested_total)\"
  " 2>/dev/null
}

inf "audit accounting — run $RUN_ID  (gateways: $GATEWAY) — waiting ${AUDIT_SETTLE_SECONDS}s for the gw queue to flush…"
sleep "$AUDIT_SETTLE_SECONDS"

for gw in $GATEWAY; do
  table="$(cfg AUDIT_TABLE "$gw")"
  [ -n "$table" ] || { inf "  $gw: no audit table — skipped"; continue; }
  sent="$(int_or "$(on loadtest "cat $REMOTE_OUT/$RUN_ID/$gw/results-*.jsonl 2>/dev/null | wc -l" 2>/dev/null | tr -dc '0-9')" 0)"

  if [ "$gw" != "nexus" ]; then
    got="$(int_or "$(pg_count "$gw" "$table")" 0)"
    pct=$(( sent > 0 ? 100 * got / sent : 0 ))
    ok "  $gw: $table = $got rows of $sent sent (${pct}% persisted) — best-effort logging, no durable queue"
    continue
  fi

  read -r pg nats enq drop pois spilled reingested <<<"$(read_nexus_accounting)"
  pg="$(int_or "$pg" 0)"; enq="$(int_or "$enq" 0)"; drop="$(int_or "$drop" 0)"
  pois="$(int_or "$pois" 0)"; spilled="$(int_or "$spilled" 0)"; reingested="$(int_or "$reingested" 0)"
  if [ "$(int_or "$nats" -1)" -lt 0 ]; then
    warn "  nexus: PG=$pg of sent=$sent — couldn't read the NATS backlog (nats CLI/consumer?); cannot prove accounting"
    continue
  fi
  spill=$(( spilled > reingested ? spilled - reingested : 0 ))   # records still on disk
  acct=$(( pg + nats + spill ))
  apct=$(( sent > 0 ? 100 * acct / sent : 0 )); [ "$apct" -gt 100 ] && apct=100

  # 1) the gw's own verdict. dropped>0 or poisoned>0 is the ONLY real data loss.
  if [ "$drop" -gt 0 ] || [ "$pois" -gt 0 ]; then
    warn "  nexus — gw audit reports LOSS: dropped=$drop, poisoned=$pois (enqueued=$enq). This is real — investigate."
  else
    ok "  nexus — gw audit: enqueued=$enq, dropped=0, poisoned=0  → source dropped nothing"
  fi
  # 2) where every event is right now.
  if [ "$apct" -ge 99 ]; then
    ok "         accounted: PG=$pg + NATS-queued=$nats + spill=$spill = $acct of $sent sent (${apct}%) — persisted or durably queued"
  else
    warn "         accounted: PG=$pg + NATS=$nats + spill=$spill = $acct of $sent sent (only ${apct}%) — $((sent-acct)) unaccounted; re-check after more drain"
  fi
done
