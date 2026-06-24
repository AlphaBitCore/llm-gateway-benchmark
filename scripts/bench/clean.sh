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
    on "$gw" "PGPASSWORD='$PG_PASSWORD' psql -h localhost -U '$PG_USER' -d '$PG_DB' -v ON_ERROR_STOP=1 -c \"$trunc\" -c \"$verify\"" \
      && ok "  PG truncated + verified empty ($tables)" \
      || die "clean FAILED on $gw — traffic data may remain; a benchmark on dirty data is invalid"
  fi
  # Redis is host-native on each gateway box; pure cache → safe to flush. Verify empty.
  local dbsize; dbsize="$(on "$gw" 'redis-cli flushall >/dev/null 2>&1; redis-cli dbsize 2>/dev/null' 2>/dev/null || echo '?')"
  [ "$dbsize" = "0" ] && ok "  Redis flushed (dbsize 0)" || warn "  Redis flush unverified (dbsize=$dbsize) on $gw"
}

for gw in $GATEWAYS; do clean_gw "$gw"; done
ok "clean complete for: $GATEWAYS"
