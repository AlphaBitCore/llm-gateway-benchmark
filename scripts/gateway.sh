#!/usr/bin/env bash
# gateway.sh — manage ONE gateway box's whole lifecycle (stack + provisioning + access) so you
# benchmark gateways one at a time without keeping them all running. Every command leaves the rig
# consistent: after it returns, the control box's inventory + bench targets + passwordless SSH all
# reflect reality, so `scripts/bench/run-tiers.sh` just works against the box you brought up.
#
#   scripts/gateway.sh up       <gw>        # CFN create the box (if absent) + provision it
#   scripts/gateway.sh down     <gw>        # CFN terminate the box  → frees its vCPU + cost
#   scripts/gateway.sh redeploy <gw>        # re-apply STACK + ANSIBLE in place (push template/role/
#                                           #   artifact changes to an already-up box; no terminate)
#   scripts/gateway.sh rebuild  <gw>        # down + up — terminate and recreate FRESH, then provision
#   scripts/gateway.sh swap <old> <new>     # down <old>, then up <new> — finish one, start the next
#
# <gw> ∈ nexus bifrost litellm kong portkey tensorzero agentgateway. (mock / loadtest / control are always-on.)
#
# After EVERY command it refreshes the control box's access + IP state (the only place gateway IPs
# live — the loadtest box gets its --target from the inventory at run time, nothing static there):
#   • control-ssh-setup.sh  → passwordless SSH to the new box + ~/.ssh/config host→privateIP aliases
#   • gen-inventory.sh      → ansible/inventory.ini + ansible/host_targets.env (the bench targets)
# So a rebuilt box's NEW private IP propagates everywhere automatically.
#
# Run it from the CONTROL BOX (it has AWS creds via its IAM role + ansible + the repo + the key),
# or a laptop with AWS creds + ansible + the stack key (export KEY_FILE). STACK / REGION come from
# deploy.env or the environment, same as deploy.sh.
#
# "up" CFN-creates the box, so the account needs spare vCPU — that's why `swap`/`rebuild` bring the
# old box DOWN first. CFN only ever touches the toggled box; other boxes (and any running
# benchmark on another box) are untouched.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
[ -f "$ROOT/deploy.env" ] && { set -a; . "$ROOT/deploy.env"; set +a; }
STACK="${STACK:-gw-bench}"; REGION="${REGION:-us-east-1}"
TEMPLATE="$ROOT/cloudformation/perf-matrix-stack.yaml"
GATEWAYS="nexus bifrost litellm kong portkey tensorzero agentgateway"
aws_(){ aws --region "$REGION" "$@"; }
die(){ echo "✗ $*" >&2; exit 1; }

valid_gw(){ case " $GATEWAYS " in *" $1 "*) ;; *) die "unknown gateway '$1' (one of: $GATEWAYS)";; esac; }
# nexus → DeployNexus, litellm → DeployLitellm
deploy_param(){ printf 'Deploy%s%s' "$(printf %s "${1:0:1}" | tr '[:lower:]' '[:upper:]')" "${1:1}"; }

# Flip Deploy<Gw>=<true|false> on the stack, keeping EVERY other parameter at its current value
# (read the live param keys so this never drifts when the template gains/loses a parameter). Always
# re-applies the on-disk template, so it also picks up template edits (that's the "stack" half of
# redeploy). "No updates to perform" — same params AND unchanged template — is fine, not an error.
cfn_apply(){
  local gw="$1" val="$2" param out; param="$(deploy_param "$gw")"
  echo "→ CFN $param=$val  (stack '$STACK' / $REGION)…"
  local params=("ParameterKey=$param,ParameterValue=$val") k
  for k in $(aws_ cloudformation describe-stacks --stack-name "$STACK" \
               --query 'Stacks[0].Parameters[].ParameterKey' --output text); do
    [ "$k" = "$param" ] || params+=("ParameterKey=$k,UsePreviousValue=true")
  done
  if out="$(aws_ cloudformation update-stack --stack-name "$STACK" --template-body "file://$TEMPLATE" \
              --capabilities CAPABILITY_IAM --parameters "${params[@]}" 2>&1)"; then
    echo "  waiting for the stack update…"
    aws_ cloudformation wait stack-update-complete --stack-name "$STACK" \
      || die "stack update did not complete — check CFN events for '$STACK'"
    echo "  ✓ stack updated"
  else
    case "$out" in
      *"No updates are to be performed"*) echo "  ✓ stack already current (no change)" ;;
      *VcpuLimit*|*vCPU*)                 die "vCPU quota exceeded — bring another gateway DOWN first, then retry" ;;
      *)                                  die "CFN update failed: $out" ;;
    esac
  fi
}

# Rebuild the inventory + bench targets from the live stack. On the control box gen-inventory
# auto-detects the control box's own key (id_ed25519/id_ecdsa/id_rsa/…); off-box export
# KEY_FILE so it uses the stack .pem.
regen_inventory(){ AWS_REGION="$REGION" "$ROOT/scripts/gen-inventory.sh" "$STACK" ${KEY_FILE:+"$KEY_FILE"} >/dev/null; }

# After any stack change, make the control box's access + IP state match reality: passwordless SSH
# to every live box (+ fresh ~/.ssh/config), then regenerate inventory.ini + host_targets.env.
refresh_access(){
  echo "→ refreshing passwordless SSH + inventory/targets (control's view of the rig)…"
  [ -x "$ROOT/scripts/control-ssh-setup.sh" ] \
    && STACK="$STACK" REGION="$REGION" "$ROOT/scripts/control-ssh-setup.sh" >/dev/null 2>&1 \
    || echo "  (control-ssh-setup skipped — not present or failed; inventory still refreshed)"
  regen_inventory
  echo "  ✓ control box sees the current IPs; passwordless SSH asserted"
}

provision_gw(){
  local gw="$1"
  echo "→ provisioning $gw via Ansible (common + datastore + $gw role; site.yml's gate reconciles disk throughput)…"
  # Include the gateway's dedicated DB box in the limit (spec §2): the *-db play must run so PG is
  # provisioned before the gateway connects. A gateway with no DB box (kong/portkey/tensorzero) has
  # no <gw>-db group → that limit pattern simply matches nothing, harmlessly.
  ( cd "$ROOT/ansible" && ansible-playbook -i inventory.ini site.yml --tags "$gw" --limit "$gw,$gw-db" )
}

# up == redeploy: cfn_apply(true) is idempotent (creates if absent, re-applies template if present)
# and the Ansible run is idempotent, so the same path both stands a box up and pushes updates to it.
gw_up(){
  local gw="$1"; valid_gw "$gw"
  cfn_apply "$gw" true
  refresh_access
  provision_gw "$gw"
  echo "✓ $gw is up + provisioned. Benchmark it:  GATEWAY=$gw scripts/bench/run-tiers.sh"
}

gw_down(){
  local gw="$1"; valid_gw "$gw"
  cfn_apply "$gw" false
  refresh_access      # drop the gone box from inventory/targets/ssh-config
  echo "✓ $gw terminated; its vCPU + cost are freed."
}

cmd="${1:-}"; shift || true
case "$cmd" in
  up|redeploy) [ $# -eq 1 ] || die "usage: gateway.sh $cmd <gw>";        gw_up   "$1" ;;
  down)        [ $# -eq 1 ] || die "usage: gateway.sh down <gw>";        gw_down "$1" ;;
  rebuild)     [ $# -eq 1 ] || die "usage: gateway.sh rebuild <gw>";     gw_down "$1"; gw_up "$1" ;;
  swap)        [ $# -eq 2 ] || die "usage: gateway.sh swap <old> <new>"; gw_down "$1"; gw_up "$2" ;;
  *) die "usage: gateway.sh {up <gw> | down <gw> | redeploy <gw> | rebuild <gw> | swap <old> <new>}   (gw ∈ $GATEWAYS)" ;;
esac
