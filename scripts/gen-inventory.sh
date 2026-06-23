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

# List the stack's running instances. CloudFormation auto-tags every resource with
# the stack name, so this works whether the stack creates its own VPC or reuses one.
# Output is "role<TAB>publicIp<TAB>privateIp" per line. Kept portable (no bash-4
# mapfile / associative arrays) so it runs on the stock macOS bash too.
ROWS=$(aws ec2 describe-instances --region "$REGION" \
  --filters "Name=tag:aws:cloudformation:stack-name,Values=$STACK" "Name=instance-state-name,Values=running" \
  --query "Reservations[].Instances[].[Tags[?Key=='Role']|[0].Value, PublicIpAddress, PrivateIpAddress]" \
  --output text)

# field <role> <col>  ->  col 2 = public IP, col 3 = private IP ("" if none)
field() { echo "$ROWS" | awk -v r="$1" -v c="$2" '$1==r{v=$c} END{if(v!="None")print v}'; }

# --- inventory.ini ---
{
  for role in mock nexus bifrost litellm kong portkey tensorzero loadtest; do
    pub=$(field "$role" 2); priv=$(field "$role" 3)
    [ -n "$pub" ] || continue
    echo "[$role]"
    echo "$pub private_ip=$priv"
    echo
  done
  echo "[all:vars]"
  echo "ansible_user=ec2-user"
  echo "ansible_ssh_private_key_file=$KEY"
  echo "ansible_ssh_common_args=-o StrictHostKeyChecking=no"
  # VPC CIDR (the deploy script resolves it) so the mock allows same-subnet gateways.
  [ -n "${VPC_CIDR:-}" ] && echo "vpc_cidr=$VPC_CIDR"
} > "$INV"

# --- host_targets.env (private IPs — same-subnet, low latency) ---
{
  echo "NEXUS=$(field nexus 3):3050;            NEXUS_MODEL=mock-gpt-4o"
  echo "BIFROST=$(field bifrost 3):8080;        BIFROST_MODEL=mock-provider/mock-gpt-4o"
  echo "LITELLM=$(field litellm 3):4000;        LITELLM_MODEL=mock-gpt-4o"
  echo "KONG=$(field kong 3):8000;              KONG_MODEL=mock-gpt-4o"
  echo "PORTKEY=$(field portkey 3):8787;        PORTKEY_MODEL=mock-gpt-4o"
  echo "TENSORZERO=$(field tensorzero 3):3000;  TENSORZERO_MODEL=tensorzero::model_name::mock-gpt-4o"
} > "$TARGETS"

echo "✓ wrote $INV"
echo "✓ wrote $TARGETS"
echo "mock private IP: $(field mock 3)  (gateways forward here :3062)"
echo
echo "next: cd $ROOT/ansible && ansible-playbook -i inventory.ini site.yml"
