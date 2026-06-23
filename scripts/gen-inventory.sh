#!/bin/bash
# Build the Ansible inventory + loadtest targets from a deployed CloudFormation stack.
# Reads EC2 instances tagged Role=<role> (set by the template) and emits:
#   ansible/inventory.ini      (per-role groups, public IP for SSH, private_ip var)
#   ansible/host_targets.env   (private IP:port + model per gateway, for run-matrix.sh)
#
# Usage: scripts/gen-inventory.sh <stack-name> <ssh-key.pem> [aws-region]
set -euo pipefail

STACK="${1:?usage: gen-inventory.sh <stack-name> <ssh-key.pem> [region]}"
KEY="${2:?ssh private key path required}"
REGION="${3:-${AWS_REGION:-us-east-1}}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
INV="$ROOT/ansible/inventory.ini"
TARGETS="$ROOT/ansible/host_targets.env"

# Resolve the VPC of the stack, then list its instances with Role/PublicIp/PrivateIp.
VPC=$(aws cloudformation describe-stack-resources --stack-name "$STACK" --region "$REGION" \
  --query "StackResources[?ResourceType=='AWS::EC2::VPC'].PhysicalResourceId" --output text)

mapfile -t ROWS < <(aws ec2 describe-instances --region "$REGION" \
  --filters "Name=vpc-id,Values=$VPC" "Name=instance-state-name,Values=running" \
  --query "Reservations[].Instances[].[Tags[?Key=='Role']|[0].Value, PublicIpAddress, PrivateIpAddress]" \
  --output text)

declare -A PUB PRIV
for r in "${ROWS[@]}"; do
  role=$(echo "$r" | awk '{print $1}'); pub=$(echo "$r" | awk '{print $2}'); priv=$(echo "$r" | awk '{print $3}')
  [ "$role" = "None" ] && continue
  PUB[$role]=$pub; PRIV[$role]=$priv
done

# --- inventory.ini ---
{
  for role in mock nexus bifrost litellm kong portkey tensorzero loadtest; do
    [ -n "${PUB[$role]:-}" ] || continue
    echo "[$role]"
    echo "${PUB[$role]} private_ip=${PRIV[$role]}"
    echo
  done
  echo "[all:vars]"
  echo "ansible_user=ec2-user"
  echo "ansible_ssh_private_key_file=$KEY"
  echo "ansible_ssh_common_args=-o StrictHostKeyChecking=no"
} > "$INV"

# --- host_targets.env (private IPs — same-subnet, low latency) ---
{
  echo "NEXUS=${PRIV[nexus]:-}:3050;            NEXUS_MODEL=mock-gpt-4o"
  echo "BIFROST=${PRIV[bifrost]:-}:8080;        BIFROST_MODEL=mock-provider/mock-gpt-4o"
  echo "LITELLM=${PRIV[litellm]:-}:4000;        LITELLM_MODEL=mock-gpt-4o"
  echo "KONG=${PRIV[kong]:-}:8000;              KONG_MODEL=mock-gpt-4o"
  echo "PORTKEY=${PRIV[portkey]:-}:8787;        PORTKEY_MODEL=mock-gpt-4o"
  echo "TENSORZERO=${PRIV[tensorzero]:-}:3000;  TENSORZERO_MODEL=mock-gpt-4o"
} > "$TARGETS"

echo "✓ wrote $INV"
echo "✓ wrote $TARGETS"
echo "mock private IP: ${PRIV[mock]:-<none>}  (gateways forward here :3062)"
echo
echo "next: cd $ROOT/ansible && ansible-playbook -i inventory.ini site.yml"
