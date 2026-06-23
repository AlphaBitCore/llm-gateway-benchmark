#!/usr/bin/env bash
# One-command bring-up for the LLM gateway benchmark rig.
#
#   ./deploy.sh
#
# Everything is configured by environment variables (all optional — the script
# detects, confirms, and creates what is missing). The only thing you may want to
# set is which boxes to deploy. Common overrides:
#
#   REGION=us-east-1            AWS region
#   KEY_NAME=my-key            EC2 key pair name (created if it does not exist)
#   VPC_ID=vpc-xxxx            target VPC (default VPC is used, or one is created)
#   SUBNET_ID=subnet-xxxx      public subnet in that VPC (auto-picked if omitted)
#   ADMIN_CIDR=1.2.3.4/32      who may reach SSH + gateway ports (your IP if omitted)
#   DEPLOY_NEXUS=true ...      per-box toggles (see PLAN output)
#   GATEWAY_TYPE / AUX_TYPE    instance types (default c6i.4xlarge)
#   ASSUME_YES=1               skip the confirmation prompt
#   PROVISION=1                also run the Ansible install after the boxes are up
#
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# ---------- config (env-overridable) ----------
REGION="${REGION:-us-east-1}"
STACK="${STACK:-gw-bench}"
NET_STACK="${NET_STACK:-${STACK}-net}"
KEY_NAME="${KEY_NAME:-llm-bench-key}"
KEY_FILE="${KEY_FILE:-$HOME/.ssh/${KEY_NAME}.pem}"
VPC_ID="${VPC_ID:-}"
SUBNET_ID="${SUBNET_ID:-}"
ADMIN_CIDR="${ADMIN_CIDR:-}"
ACCESS_CIDR="${ACCESS_CIDR:-0.0.0.0/0}"   # gateway/UI/mock/metrics ports (public so others can reproduce)
GATEWAY_TYPE="${GATEWAY_TYPE:-c6i.4xlarge}"
AUX_TYPE="${AUX_TYPE:-c6i.4xlarge}"
VOLUME_GIB="${VOLUME_GIB:-120}"
VOLUME_IOPS="${VOLUME_IOPS:-6000}"
DEPLOY_MOCK="${DEPLOY_MOCK:-true}"
DEPLOY_NEXUS="${DEPLOY_NEXUS:-true}"
DEPLOY_BIFROST="${DEPLOY_BIFROST:-true}"
DEPLOY_LOADTEST="${DEPLOY_LOADTEST:-true}"
DEPLOY_LITELLM="${DEPLOY_LITELLM:-false}"
DEPLOY_KONG="${DEPLOY_KONG:-false}"
DEPLOY_PORTKEY="${DEPLOY_PORTKEY:-false}"
DEPLOY_TENSORZERO="${DEPLOY_TENSORZERO:-false}"
ASSUME_YES="${ASSUME_YES:-0}"
PROVISION="${PROVISION:-0}"

c()  { printf "\033[%sm%s\033[0m" "$1" "$2"; }
ok() { echo "$(c 32 "✓") $*"; }
inf(){ echo "$(c 36 "•") $*"; }
warn(){ echo "$(c 33 "!") $*" >&2; }
die(){ echo "$(c 31 "✗") $*" >&2; exit 1; }
ask(){ # ask "question" -> returns 0 on yes
  [ "$ASSUME_YES" = "1" ] && return 0
  local a; read -r -p "$(c 33 "?") $1 [y/N] " a </dev/tty || true
  [[ "$a" =~ ^[Yy]$ ]]
}
aws_() { aws --region "$REGION" "$@"; }

# ---------- 0. tooling + credentials ----------
command -v aws >/dev/null || die "aws CLI not found. Install it and run 'aws configure'."
ACCT=$(aws_ sts get-caller-identity --query Account --output text 2>/dev/null) \
  || die "AWS credentials not working. Run 'aws configure' (or set AWS_PROFILE)."
ok "AWS account $ACCT in $REGION"

# ---------- 1. SSH key pair ----------
if aws_ ec2 describe-key-pairs --key-names "$KEY_NAME" >/dev/null 2>&1; then
  ok "key pair '$KEY_NAME' exists"
  [ -f "$KEY_FILE" ] || warn "private key $KEY_FILE not found locally — Ansible/SSH need it. \
Set KEY_FILE=/path/to/${KEY_NAME}.pem, or delete the key pair to recreate it."
else
  inf "key pair '$KEY_NAME' not found"
  ask "create it and save the private key to $KEY_FILE?" || die "need an SSH key pair; set KEY_NAME."
  mkdir -p "$(dirname "$KEY_FILE")"
  aws_ ec2 create-key-pair --key-name "$KEY_NAME" --query KeyMaterial --output text > "$KEY_FILE"
  chmod 600 "$KEY_FILE"
  ok "created key pair '$KEY_NAME' → $KEY_FILE"
fi

# ---------- 2. VPC + subnet ----------
verify_subnet_in_vpc() { # <subnet> <vpc>
  local v; v=$(aws_ ec2 describe-subnets --subnet-ids "$1" \
    --query "Subnets[0].VpcId" --output text 2>/dev/null) || return 1
  [ "$v" = "$2" ]
}
pick_public_subnet() { # <vpc> -> echoes a subnet id (prefers MapPublicIpOnLaunch)
  aws_ ec2 describe-subnets --filters "Name=vpc-id,Values=$1" \
    --query "Subnets[?MapPublicIpOnLaunch].SubnetId | [0]" --output text 2>/dev/null | grep -v '^None$' \
  || aws_ ec2 describe-subnets --filters "Name=vpc-id,Values=$1" \
    --query "Subnets[0].SubnetId" --output text 2>/dev/null
}

if [ -n "$VPC_ID" ]; then
  aws_ ec2 describe-vpcs --vpc-ids "$VPC_ID" >/dev/null 2>&1 || die "VPC '$VPC_ID' not found in $REGION."
  ok "using VPC $VPC_ID (from environment)"
  if [ -n "$SUBNET_ID" ]; then
    verify_subnet_in_vpc "$SUBNET_ID" "$VPC_ID" || die "subnet '$SUBNET_ID' is not in VPC '$VPC_ID'."
    ok "using subnet $SUBNET_ID (from environment)"
  else
    SUBNET_ID=$(pick_public_subnet "$VPC_ID")
    [ -n "$SUBNET_ID" ] && [ "$SUBNET_ID" != "None" ] || die "no subnet found in $VPC_ID; set SUBNET_ID."
    ok "auto-picked subnet $SUBNET_ID in $VPC_ID"
  fi
else
  DEF=$(aws_ ec2 describe-vpcs --filters Name=isDefault,Values=true \
    --query "Vpcs[0].VpcId" --output text 2>/dev/null || echo None)
  if [ -n "$DEF" ] && [ "$DEF" != "None" ]; then
    VPC_ID="$DEF"; SUBNET_ID=$(pick_public_subnet "$VPC_ID")
    ok "using default VPC $VPC_ID / subnet $SUBNET_ID"
  else
    inf "no VPC supplied and no default VPC in $REGION"
    ask "create a dedicated VPC + public subnet (stack '$NET_STACK')?" \
      || die "no network to deploy into; set VPC_ID/SUBNET_ID."
    aws cloudformation deploy --region "$REGION" --stack-name "$NET_STACK" \
      --template-file "$ROOT/cloudformation/network-stack.yaml" \
      --parameter-overrides "ProjectName=$STACK"
    VPC_ID=$(aws_ cloudformation describe-stacks --stack-name "$NET_STACK" \
      --query "Stacks[0].Outputs[?OutputKey=='VpcId'].OutputValue" --output text)
    SUBNET_ID=$(aws_ cloudformation describe-stacks --stack-name "$NET_STACK" \
      --query "Stacks[0].Outputs[?OutputKey=='SubnetId'].OutputValue" --output text)
    ok "created VPC $VPC_ID / subnet $SUBNET_ID"
  fi
fi
VPC_CIDR=$(aws_ ec2 describe-vpcs --vpc-ids "$VPC_ID" \
  --query "Vpcs[0].CidrBlock" --output text)

# ---------- 3. admin CIDR (who can reach the boxes) ----------
if [ -z "$ADMIN_CIDR" ]; then
  MYIP=$(curl -fsS --max-time 5 https://checkip.amazonaws.com 2>/dev/null | tr -d '[:space:]') || true
  if [ -n "${MYIP:-}" ]; then
    ADMIN_CIDR="$MYIP/32"; inf "detected your public IP → ADMIN_CIDR=$ADMIN_CIDR"
  else
    warn "could not detect your IP; defaulting ADMIN_CIDR=0.0.0.0/0 (open to the world)"
    ADMIN_CIDR="0.0.0.0/0"
  fi
fi

# ---------- 4. plan + confirm ----------
boxes=""
for kv in MOCK:$DEPLOY_MOCK NEXUS:$DEPLOY_NEXUS BIFROST:$DEPLOY_BIFROST LOADTEST:$DEPLOY_LOADTEST \
          LITELLM:$DEPLOY_LITELLM KONG:$DEPLOY_KONG PORTKEY:$DEPLOY_PORTKEY TENSORZERO:$DEPLOY_TENSORZERO; do
  [ "${kv#*:}" = "true" ] && boxes="$boxes ${kv%%:*}"
done
echo
echo "$(c 1 "── deploy plan ──")"
printf "  %-14s %s\n" region "$REGION"          stack "$STACK" \
                       account "$ACCT"           "key pair" "$KEY_NAME ($KEY_FILE)" \
                       VPC "$VPC_ID ($VPC_CIDR)" subnet "$SUBNET_ID" \
                       "SSH from" "$ADMIN_CIDR" \
                       "ports from" "$ACCESS_CIDR" \
                       "gateway type" "$GATEWAY_TYPE" "aux type" "$AUX_TYPE" \
                       "root volume" "${VOLUME_GIB}GiB gp3 / ${VOLUME_IOPS} IOPS" \
                       boxes "${boxes# }"
echo
ask "deploy this?" || die "aborted."

# ---------- 5. deploy ----------
inf "deploying stack '$STACK' (a few minutes)…"
aws cloudformation deploy --region "$REGION" --stack-name "$STACK" \
  --template-file "$ROOT/cloudformation/perf-matrix-stack.yaml" \
  --capabilities CAPABILITY_IAM \
  --parameter-overrides \
    "ProjectName=$STACK" "KeyName=$KEY_NAME" "VpcId=$VPC_ID" "SubnetId=$SUBNET_ID" \
    "AdminCidr=$ADMIN_CIDR" "AccessCidr=$ACCESS_CIDR" "GatewayInstanceType=$GATEWAY_TYPE" "AuxInstanceType=$AUX_TYPE" \
    "VolumeSizeGiB=$VOLUME_GIB" "VolumeIops=$VOLUME_IOPS" \
    "DeployMock=$DEPLOY_MOCK" "DeployNexus=$DEPLOY_NEXUS" "DeployBifrost=$DEPLOY_BIFROST" \
    "DeployLoadtest=$DEPLOY_LOADTEST" "DeployLitellm=$DEPLOY_LITELLM" "DeployKong=$DEPLOY_KONG" \
    "DeployPortkey=$DEPLOY_PORTKEY" "DeployTensorzero=$DEPLOY_TENSORZERO"
ok "stack '$STACK' is up"

# ---------- 6. inventory + outputs ----------
echo
echo "$(c 1 "── boxes ──")"
aws_ cloudformation describe-stacks --stack-name "$STACK" \
  --query "Stacks[0].Outputs[].[OutputKey,OutputValue]" --output text | sort | \
  while read -r k v; do printf "  %-20s %s\n" "$k" "$v"; done

if [ -f "$KEY_FILE" ]; then
  VPC_CIDR="$VPC_CIDR" "$ROOT/scripts/gen-inventory.sh" "$STACK" "$KEY_FILE" "$REGION" >/dev/null
  ok "wrote ansible/inventory.ini + ansible/host_targets.env"
else
  warn "private key $KEY_FILE missing — skipped inventory generation."
fi

# ---------- 7. optional provisioning ----------
if [ "$PROVISION" = "1" ] && [ -f "$KEY_FILE" ]; then
  inf "provisioning with Ansible…"
  ( cd "$ROOT/ansible" && ansible-playbook -i inventory.ini site.yml )
  ok "provisioned"
fi

echo
echo "$(c 1 "next:")"
echo "  install:   cd ansible && ansible-playbook -i inventory.ini site.yml   (or re-run with PROVISION=1)"
echo "  teardown:  ./down.sh"
