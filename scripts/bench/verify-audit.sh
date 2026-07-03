#!/usr/bin/env bash
# verify-audit.sh — after a run, ACCOUNT for every audit event (prove nothing was dropped).
#
# At tens of millions of records / high RPS the async audit cannot all land in PostgreSQL
# right away, so a bare "PG has 36% of sent" reads like loss when it isn't. For nexus we
# report TWO distinct things (don't conflate them):
#
#   PIPELINE LOSS (did the gw drop any audit event it CREATED?) — measured vs ENQUEUED, the
#   events the gw actually made, NOT vs sent. Two independent signals:
#     a. the gw's OWN counters from its token-gated /metrics — `dropped` + `recovery_poisoned`,
#        both 0 ⇒ dropped nothing (Prometheus omits a zero counter that never fired → absent==0);
#     b. conservation: every CREATED event is somewhere —
#          enqueued ≈ PG (landed) + NATS JetStream backlog + on-disk spill (spilled-reingested)
#                     + gw in-heap queue (≤10k, ≈0 once load stops).
#        PG + NATS + spill ≈ enqueued ⇒ every created event is persisted or DURABLY QUEUED.
#
#   COVERAGE (did every REQUEST get an audit event?) — enqueued vs SENT. < 100% at the high
#   tiers is failed/incomplete requests (nothing to audit), NOT loss — read it against the
#   report's ok%: low ok% explains low coverage; high ok% + low coverage = a real bug.
#
# Why not measure pipeline loss vs sent: at high load many sent requests fail / never complete,
# so the gw legitimately makes fewer events than sent — counting that against the pipeline would
# be a false "loss". All values are read in ONE ssh round-trip (near-simultaneous; the pipeline
# keeps draining, so reads seconds apart skew); a few-thousand residual out of millions is skew.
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
    # agentgateway has NO drop counter/metric: its writer drops a failed batch with only a
    # journald warn. Count the warns since the service's current invocation (restart.sh
    # restarted it at run start, so this window ≈ this run) to ATTRIBUTE any shortfall:
    # 0 warns ⇒ the gap is in-process queue loss (kill/OOM), not DB-write failure.
    if [ "$gw" = "agentgateway" ]; then
      warns="$(int_or "$(on agentgateway 'journalctl _SYSTEMD_INVOCATION_ID=$(systemctl show -p InvocationID --value agentgateway) 2>/dev/null | grep -c "failed to persist request log batch" || true' 2>/dev/null | tr -dc '0-9')" 0)"
      if [ "$warns" = 0 ]; then
        inf "         journal: 0 'failed to persist' warns this run — any shortfall is not DB-write failure"
      else
        warn "         journal: $warns 'failed to persist request log batch' warns this run — shortfall includes dropped batches"
      fi
    fi
    continue
  fi

  read -r pg nats enq drop pois spilled reingested <<<"$(read_nexus_accounting)"
  pg="$(int_or "$pg" 0)"; enq="$(int_or "$enq" 0)"; drop="$(int_or "$drop" 0)"
  pois="$(int_or "$pois" 0)"; spilled="$(int_or "$spilled" 0)"; reingested="$(int_or "$reingested" 0)"
  if [ "$(int_or "$nats" -1)" -lt 0 ]; then
    warn "  nexus: PG=$pg of sent=$sent — couldn't read the NATS backlog (nats CLI/consumer?); cannot prove accounting"
    continue
  fi
  if [ "$enq" -le 0 ]; then
    warn "  nexus: couldn't read the gw audit metrics (enqueued=0) — PG=$pg NATS=$nats spill of $sent sent; can't compute pipeline/coverage (check the /metrics token)."
    continue
  fi
  spill=$(( spilled > reingested ? spilled - reingested : 0 ))   # records still on disk
  acct=$(( pg + nats + spill ))
  # PIPELINE loss — did the gw DROP any audit event it CREATED? Conservation is measured against
  # ENQUEUED (the events the gw actually made), NOT sent: at high load many sent requests fail /
  # don't complete, so the gw legitimately makes fewer events than sent — blaming the pipeline for
  # those would be a false "loss". dropped/poisoned are the gw's own drop counters.
  ppct=$(( enq > 0 ? 100 * acct / enq : 0 )); [ "$ppct" -gt 100 ] && ppct=100
  # COVERAGE — how many SENT requests got an audit event. < 100% at the high tiers is failed/
  # incomplete requests (no event to make), NOT loss; read it against the report's ok% — low ok%
  # explains low coverage, but high ok% + low coverage would be a real audit-coverage bug.
  cpct=$(( sent > 0 ? 100 * enq / sent : 0 )); [ "$cpct" -gt 100 ] && cpct=100

  if [ "$drop" -gt 0 ] || [ "$pois" -gt 0 ]; then
    warn "  nexus — gw audit reports LOSS: dropped=$drop, poisoned=$pois (enqueued=$enq) — real, investigate."
  elif [ "$ppct" -ge 99 ]; then
    ok "  nexus — pipeline LOSSLESS: enqueued=$enq, dropped=0, poisoned=0 · landed PG=$pg + NATS=$nats + spill=$spill = $acct (${ppct}% of enqueued)"
  else
    warn "  nexus — pipeline: PG=$pg + NATS=$nats + spill=$spill = $acct of enqueued=$enq (only ${ppct}%) — $((enq-acct)) created events unaccounted; re-check after more drain"
  fi
  inf "         coverage: enqueued=$enq of $sent sent (${cpct}%) — audit events created per request; the rest are failed/incomplete requests (compare the report's ok%)"
done
