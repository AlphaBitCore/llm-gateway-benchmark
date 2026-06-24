#!/usr/bin/env bash
# clean.sh — wipe traffic/log state on every selected gateway so a run starts
# from zero: TRUNCATE the per-gateway traffic tables + FLUSH Redis. Idempotent;
# missing tables are skipped (each gateway stores logs differently).
#
#   scripts/bench/clean.sh
set -euo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
load_env

# --- deep clean recipes (used when DEEP_CLEAN=1) ----------------------------
# A running gateway keeps flushing its in-memory log buffer into PG right after a plain
# TRUNCATE, so the clean never sticks ("still has N rows after clean"). Deep clean stops
# the gateway's services (dropping the in-mem buffer) and purges any DURABLE backlog, so
# the TRUNCATE starts from — and stays at — zero, then restarts the services. Applied to
# EVERY gateway so the comparison stays fair (none starts dirtier than another). Per gw
# (override in bench.env):
#   DEEP_CLEAN_STOP_<gw>   space-separated systemd services to stop before / start
#                          (reverse order) after the truncate — dropping the in-mem buffer.
#   DEEP_CLEAN_PURGE_<gw>  optional shell run on the box to drop a DURABLE backlog.
# nexus is the only one with a durable backlog: its async audit (gw -> in-heap queue ->
# NATS JetStream NEXUS_EVENTS -> hub -> PG, plus an on-disk spill spool the recovery
# sweeper replays) survives a plain TRUNCATE and even deleting the JetStream store dir
# (nats restores it on restart), so we `nats stream purge` it + wipe the spill spool
# (needs the `nats` CLI from the nexus Ansible role; NEXUS_AUTH is left intact). The rest
# buffer only in-process, so stopping the service is enough.
# NOTE: only nexus is verified on a live box; the rest are best-effort (service name from
# their role + the in-process-buffer assumption) — re-verify when those boxes are deployed.
: "${DEEP_CLEAN_STOP_nexus:=nexus-ai-gateway nexus-hub}"
: "${DEEP_CLEAN_PURGE_nexus:=/usr/local/bin/nats stream purge NEXUS_EVENTS --force && sudo rm -rf /var/lib/nexus/audit-spool/ai-gateway}"
: "${DEEP_CLEAN_STOP_bifrost:=bifrost}"
: "${DEEP_CLEAN_STOP_litellm:=litellm}"
: "${DEEP_CLEAN_STOP_kong:=kong}"
: "${DEEP_CLEAN_STOP_portkey:=portkey}"
: "${DEEP_CLEAN_STOP_tensorzero:=tensorzero}"

clean_gw() {
  local gw="$1"
  inf "clean: $gw"
  # Deep clean (DEEP_CLEAN=1): stop this gateway's services + purge any durable backlog
  # so the TRUNCATE below starts from zero and nothing re-fills it. Recipes defined above.
  local dc_stop dc_purge
  dc_stop="$(cfg DEEP_CLEAN_STOP "$gw")"
  dc_purge="$(cfg DEEP_CLEAN_PURGE "$gw")"
  if [ "${DEEP_CLEAN:-0}" = "1" ] && [ -n "$dc_stop$dc_purge" ]; then
    inf "  deep clean: stop [${dc_stop:-none}]${dc_purge:+ + purge durable backlog}"
    on "$gw" "${dc_stop:+sudo systemctl stop $dc_stop; }${dc_purge:+$dc_purge}" \
      && ok "  deep clean: services stopped${dc_purge:+ + backlog purged}" \
      || die "deep clean failed on $gw — backlog may remain"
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
  # Deep clean: restart the stopped services (reverse stop order) now that the tables +
  # backlog are empty, so the cycle's restart/health/run proceed from a clean baseline.
  if [ "${DEEP_CLEAN:-0}" = "1" ] && [ -n "$dc_stop" ]; then
    local dc_start="" s; for s in $dc_stop; do dc_start="$s${dc_start:+ }$dc_start"; done
    inf "  deep clean: restart [$dc_start]"
    on "$gw" "sudo systemctl start $dc_start" \
      && ok "  deep clean: $gw services back up" \
      || die "$gw services failed to restart after deep clean"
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
