#!/usr/bin/env bash
# clean.sh — wipe traffic/log state on every selected gateway so a run starts
# from zero: TRUNCATE the per-gateway traffic tables + FLUSH Redis. Idempotent;
# missing tables are skipped (each gateway stores logs differently).
#
#   scripts/bench/clean.sh
set -euo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
load_env

clean_gw() {
  local gw="$1"
  inf "clean: $gw"
  # nexus deep clean (NEXUS_DEEP_CLEAN=1). nexus's audit is async: events go
  # gw -> in-heap queue -> NATS JetStream (NEXUS_EVENTS) -> hub -> PG, plus an on-disk
  # spill spool the recovery sweeper REPLAYS. At ~40k RPS the pipeline can't keep up, so
  # a run ends with millions of events still queued; a plain TRUNCATE never sticks (the
  # consumer + spill-recovery re-fill traffic_event right after — deleting the JetStream
  # store dir does NOT help, nats restores it on restart). To start each run from a truly
  # empty state: stop the producer (ai-gateway, which also drops the in-heap queue) +
  # consumer (hub), `nats stream purge` the NEXUS_EVENTS backlog, wipe the spill spool,
  # then TRUNCATE below with both down. NEXUS_AUTH (auth/JWKS) is deliberately left intact.
  if [ "$gw" = "nexus" ] && [ "${NEXUS_DEEP_CLEAN:-0}" = "1" ]; then
    inf "  nexus deep clean: stop ai-gateway+hub, purge NEXUS_EVENTS + spill spool"
    on nexus 'sudo systemctl stop nexus-ai-gateway nexus-hub; /usr/local/bin/nats stream purge NEXUS_EVENTS --force && sudo rm -rf /var/lib/nexus/audit-spool/ai-gateway' \
      && ok "  NATS NEXUS_EVENTS + spill spool purged (producer+consumer stopped for truncate)" \
      || die "nexus deep clean (purge) failed — backlog may remain"
  fi
  local tables; tables="$(cfg CLEAN_TABLES "$gw")"
  if [ -n "$tables" ]; then
    # Build a guarded TRUNCATE (skip tables that don't exist) + a verify that RAISEs
    # if any table still has rows after — so a failed clean fails the run loudly
    # rather than silently benchmarking on dirty data.
    local trunc="" verify="" t
    IFS=',' read -ra arr <<< "$tables"
    for t in "${arr[@]}"; do
      t="$(echo "$t" | tr -d ' ')"; [ -n "$t" ] || continue
      trunc+="DO \$\$ BEGIN IF to_regclass('public.$t') IS NOT NULL THEN EXECUTE 'TRUNCATE TABLE public.\"$t\" CASCADE'; END IF; END \$\$;"
      verify+="DO \$\$ DECLARE n bigint; BEGIN IF to_regclass('public.$t') IS NOT NULL THEN EXECUTE 'SELECT count(*) FROM public.\"$t\"' INTO n; IF n > 0 THEN RAISE EXCEPTION '$t still has % rows after clean', n; END IF; END IF; END \$\$;"
    done
    # Send the SQL over ssh as STDIN to `psql -f -`, NOT as a -c argument. The
    # plpgsql DO blocks use $$ dollar-quoting; passed on the command line, the
    # remote shell would expand $$ to its own PID (→ "syntax error near 4165").
    # As piped stdin the remote shell never parses the SQL body, so $$ survives.
    local host; host="$(inv_pub "$gw")"
    # Retry the truncate+verify: even after the deep clean above, a few in-flight audit
    # inserts can land right after TRUNCATE and trip the verify. Re-truncate until it
    # sticks (any residual drains within seconds) rather than failing the run on a
    # transient race; a genuinely dirty table still fails loudly after the retries.
    local tries="${CLEAN_TRUNCATE_RETRIES:-8}" cleaned=0 i
    for i in $(seq 1 "$tries"); do
      if printf '%s\n%s\n' "$trunc" "$verify" \
          | ssh "${SSH_OPTS[@]}" "$SSH_USER@$host" \
              "PGPASSWORD='$PG_PASSWORD' psql -h localhost -U '$PG_USER' -d '$PG_DB' -v ON_ERROR_STOP=1 -f -" 2>/dev/null; then
        cleaned=1; break
      fi
      inf "  clean attempt $i/$tries on $gw saw residual rows (audit still draining) — retry in 3s"
      sleep 3
    done
    [ "$cleaned" = 1 ] && ok "  PG truncated + verified empty ($tables)" \
      || die "clean FAILED on $gw after $tries tries — traffic data may remain; a benchmark on dirty data is invalid"
  fi
  # nexus deep clean: bring the producer+consumer back up now that PG/NATS/spill are all
  # empty, so the cycle's restart/health/run proceed normally.
  if [ "$gw" = "nexus" ] && [ "${NEXUS_DEEP_CLEAN:-0}" = "1" ]; then
    inf "  nexus deep clean: restart ai-gateway+hub (fresh empty NEXUS_EVENTS + spill)"
    on nexus 'sudo systemctl start nexus-hub nexus-ai-gateway' \
      && ok "  nexus ai-gateway+hub back up" \
      || die "nexus services failed to restart after deep clean"
  fi
  # Redis is host-native on each gateway box; pure cache → safe to flush. Verify empty.
  # The CLI name varies by distro/package (AL2023 ships redis6 → `redis6-cli`, some
  # use valkey), so resolve whichever exists rather than hardcoding `redis-cli` —
  # a missing binary would silently skip the flush and leave a STALE cache that
  # poisons the next run (cache hits inflate a gateway's numbers). NOCLI = no redis
  # on that box (e.g. a gateway that doesn't use one) → informational, not a failure.
  local dbsize
  dbsize="$(on "$gw" 'c=$(command -v redis-cli || command -v redis6-cli || command -v valkey-cli); \
    [ -n "$c" ] && { "$c" flushall >/dev/null 2>&1; "$c" dbsize 2>/dev/null; } || echo NOCLI' 2>/dev/null || echo '?')"
  case "$dbsize" in
    0)     ok "  Redis flushed (dbsize 0)" ;;
    NOCLI) inf "  no redis CLI on $gw (gateway has no local cache) — skipped" ;;
    *)     warn "  Redis flush unverified (dbsize=$dbsize) on $gw" ;;
  esac
}

# Safety gate: show WHICH account/region/boxes this is about to wipe + cross-check the
# inventory really belongs to that account, then confirm — clean.sh TRUNCATEs, so a
# wrong/stale inventory must not silently destroy the wrong environment's data.
preflight
confirm "TRUNCATE traffic tables + flush Redis on [$GATEWAYS] above?" || die "aborted — nothing changed."

for gw in $GATEWAYS; do clean_gw "$gw"; done
ok "clean complete for: $GATEWAYS"
