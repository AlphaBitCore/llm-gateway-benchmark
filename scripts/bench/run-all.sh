#!/usr/bin/env bash
# run-all.sh — run the full prompt-size tier suite (run-tiers.sh) for EVERY deployed
# gateway. The gateway list and all box IPs are discovered DYNAMICALLY from the Ansible
# inventory, which scripts/gen-inventory.sh builds from the live CloudFormation stack —
# nothing (no IP, no gateway name) is hardcoded here.
#
#   scripts/bench/run-all.sh                 # every gateway in the inventory
#   GATEWAY="nexus bifrost" scripts/bench/run-all.sh   # only these
#   REGEN_INVENTORY=1 scripts/bench/run-all.sh          # refresh IPs from CFN first
set -uo pipefail
BENCH_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$BENCH_DIR/../.." && pwd)"

# Optionally refresh inventory/host_targets from the CloudFormation stack (IPs not hardcoded).
if [ "${REGEN_INVENTORY:-0}" = "1" ]; then
  [ -f "$ROOT/deploy.env" ] && . "$ROOT/deploy.env"
  "$ROOT/scripts/gen-inventory.sh" "${STACK:?set STACK in deploy.env}" \
    "${KEY_FILE:?set KEY_FILE in deploy.env}" "${REGION:-us-east-1}"
fi

INV="${INVENTORY:-$ROOT/ansible/inventory.ini}"
[ -f "$INV" ] || { echo "no inventory at $INV — run scripts/gen-inventory.sh first (queries the CFN stack)"; exit 1; }

# Discover deployed gateways = inventory groups that exist AND have a host line. Honour an
# explicit GATEWAY override, but still filter it to what's actually in the inventory.
ALL="nexus bifrost litellm kong portkey tensorzero agentgateway"
candidates="${GATEWAY:-$ALL}"
found=""
for gw in $candidates; do
  if awk -v g="[$gw]" '$0==g{f=1;next} /^\[/{f=0} f&&NF{print;exit}' "$INV" | grep -q .; then
    found="$found $gw"
  fi
done
found="$(echo $found | xargs)"
[ -n "$found" ] || { echo "no matching gateways present in $INV"; exit 1; }

echo "=== gateways discovered in inventory: $found ==="
echo "=== running the full tier suite for each (one report per gateway-tier) ==="
for gw in $found; do
  echo
  echo "================================================================"
  echo "==  GATEWAY: $gw"
  echo "================================================================"
  GATEWAY="$gw" "$BENCH_DIR/run-tiers.sh" || echo "!! $gw suite reported errors (continuing)"
done

echo
echo "=== ALL gateways done. Reports: ==="
ls -1 "$ROOT"/results/*/report.md 2>/dev/null || echo "(none found)"
