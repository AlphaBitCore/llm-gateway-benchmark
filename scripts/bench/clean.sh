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
    # Build a guarded TRUNCATE: skip tables that don't exist (to_regclass IS NULL).
    local sql="" t
    IFS=',' read -ra arr <<< "$tables"
    for t in "${arr[@]}"; do
      t="$(echo "$t" | tr -d ' ')"; [ -n "$t" ] || continue
      sql+="DO \$\$ BEGIN IF to_regclass('public.$t') IS NOT NULL THEN EXECUTE 'TRUNCATE TABLE public.\"$t\" CASCADE'; RAISE NOTICE 'truncated %','$t'; END IF; END \$\$;"
    done
    on "$gw" "PGPASSWORD='$PG_PASSWORD' psql -h localhost -U '$PG_USER' -d '$PG_DB' -v ON_ERROR_STOP=1 -c \"$sql\"" \
      && ok "  PG tables truncated ($tables)" || warn "  PG truncate had issues on $gw"
  fi
  # Redis is host-native on each gateway box; pure cache → safe to flush.
  on "$gw" 'redis-cli flushall >/dev/null 2>&1 && echo flushed || true' >/dev/null \
    && ok "  Redis flushed" || warn "  Redis flush skipped on $gw"
}

for gw in $GATEWAYS; do clean_gw "$gw"; done
ok "clean complete for: $GATEWAYS"
