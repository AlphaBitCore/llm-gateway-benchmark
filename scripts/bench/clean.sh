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
    printf '%s\n%s\n' "$trunc" "$verify" \
      | ssh "${SSH_OPTS[@]}" "$SSH_USER@$host" \
          "PGPASSWORD='$PG_PASSWORD' psql -h localhost -U '$PG_USER' -d '$PG_DB' -v ON_ERROR_STOP=1 -f -" \
      && ok "  PG truncated + verified empty ($tables)" \
      || die "clean FAILED on $gw — traffic data may remain; a benchmark on dirty data is invalid"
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
