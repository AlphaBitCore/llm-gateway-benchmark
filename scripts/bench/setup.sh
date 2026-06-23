#!/usr/bin/env bash
# setup.sh — apply the per-run experiment knobs before a benchmark. Currently
# the nexus hooks dimension (NEXUS_HOOKS=off|on): toggles whether the seeded
# compliance rule packs are active, then reloads the gateway so it rebuilds the
# hook pipeline. This is a committed, repeatable operation — not a manual edit.
#
# off → rule_pack_install.enabled=false for all installs → no pipeline is built
#       (the clean hot path). on → enabled=true (the seeded packs run).
#
#   scripts/bench/setup.sh
set -euo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
load_env

setup_nexus_hooks() {
  local want="$1"   # off|on
  local enabled; [ "$want" = "on" ] && enabled="true" || enabled="false"
  inf "nexus hooks → $want (rule_pack_install.enabled=$enabled)"
  on nexus "PGPASSWORD='$PG_PASSWORD' psql -h localhost -U '$PG_USER' -d '$PG_DB' -v ON_ERROR_STOP=1 \
    -c \"UPDATE rule_pack_install SET enabled=$enabled;\" \
    -tAc \"SELECT count(*) FILTER (WHERE enabled), count(*) FROM rule_pack_install;\""
  # Reload the gateway so the hook pipeline is rebuilt from the new install set.
  on nexus 'sudo systemctl restart nexus-ai-gateway'
  on nexus 'for i in $(seq 1 40); do curl -fsS -o /dev/null http://127.0.0.1:3050/healthz 2>/dev/null && break; sleep 1; done; true'
  ok "nexus hooks set to $want and gateway reloaded"
}

for gw in $GATEWAYS; do
  case "$gw" in
    nexus) setup_nexus_hooks "${NEXUS_HOOKS:-off}" ;;
    *)     inf "setup: $gw — no per-run knobs (audit/compat fixed by Ansible)" ;;
  esac
done
ok "setup complete"
