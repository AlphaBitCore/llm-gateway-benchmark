#!/usr/bin/env bash
# deploy-gateways.sh — bring up one or more gateways that ship DISABLED by default.
#
# The CFN template gates each gateway behind a Deploy<Gw>=true/false param; litellm, kong,
# portkey, tensorzero default OFF (only mock/nexus/bifrost/loadtest are on). This flips the
# gateways you name to ON (preserving every other stack param), waits for CloudFormation,
# refreshes the Ansible inventory, then provisions each (common + datastore + the gateway's
# role). Idempotent: naming an already-deployed gateway just re-provisions it.
#
#   scripts/deploy-gateways.sh litellm kong                              # two of them
#   scripts/deploy-gateways.sh litellm kong portkey tensorzero bifrost agentgateway   # all the rest
#
# Env (or repo-root deploy.env): STACK (gw-bench), REGION (us-east-1), KEY_FILE (the stack
# SSH key .pem, used by gen-inventory + Ansible). AWS_PROFILE = your shell default.
#
# NOTE: the litellm/kong/portkey/tensorzero roles are best-effort and not yet verified on a
# live box — the first deploy of one may need a fix in its role. nexus/bifrost are proven.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
[ -f "$ROOT/deploy.env" ] && . "$ROOT/deploy.env"
STACK="${STACK:-gw-bench}"; REGION="${REGION:-us-east-1}"
KEY_FILE="${KEY_FILE:?set KEY_FILE (path to the stack SSH key .pem) in deploy.env or the env}"

[ $# -ge 1 ] || {
  echo "usage: deploy-gateways.sh <gateway>...  (litellm | kong | portkey | tensorzero | bifrost | nexus)" >&2
  exit 1; }

# Map each gateway arg to its CFN Deploy<Gw> param (capitalize the first letter only:
# litellm->DeployLitellm, tensorzero->DeployTensorzero) and validate it.
known="litellm kong portkey tensorzero bifrost nexus agentgateway"
params=()
for gw in "$@"; do
  case " $known " in *" $gw "*) ;; *) echo "unknown gateway '$gw' (known: $known)" >&2; exit 1;; esac
  params+=("Deploy$(printf '%s' "${gw:0:1}" | tr a-z A-Z)${gw:1}")
done

# Set the requested Deploy* keys to "true" and keep every other stack param at its current
# value (UsePreviousValue) — so enabling these gateways disturbs nothing else.
keys_re="^($(IFS='|'; echo "${params[*]}"))$"
echo ">> enabling in CFN: ${params[*]}"
new_params="$(aws cloudformation describe-stacks --region "$REGION" --stack-name "$STACK" \
  --query 'Stacks[0].Parameters' --output json \
  | jq -c --arg re "$keys_re" \
      'map(if (.ParameterKey|test($re)) then {ParameterKey,ParameterValue:"true"} else {ParameterKey,UsePreviousValue:true} end)')"

if err="$(aws cloudformation update-stack --region "$REGION" --stack-name "$STACK" \
      --use-previous-template --capabilities CAPABILITY_NAMED_IAM CAPABILITY_IAM \
      --parameters "$new_params" 2>&1)"; then
  echo ">> stack update started; waiting for UPDATE_COMPLETE…"
  aws cloudformation wait stack-update-complete --region "$REGION" --stack-name "$STACK"
elif printf '%s' "$err" | grep -q "No updates are to be performed"; then
  echo ">> already enabled in CFN — continuing to (re)provision"
else
  printf '%s\n' "$err" >&2; exit 1
fi

echo ">> refreshing inventory"
"$ROOT/scripts/gen-inventory.sh" "$STACK" "$KEY_FILE" "$REGION"

# Provision each: site.yml runs `common` (tagged always) + that gateway's datastore+role
# (tagged with the gateway name), limited to its host group.
cd "$ROOT/ansible"
for gw in "$@"; do
  echo ">> provisioning $gw"
  ansible-playbook -i inventory.ini site.yml --tags "$gw" --limit "$gw"
done

echo ">> done — $* up. Check: scripts/box.sh state   Then benchmark: GATEWAY=<gw> scripts/bench/run-tiers.sh"
