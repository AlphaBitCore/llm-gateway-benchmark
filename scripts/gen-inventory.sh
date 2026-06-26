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

# Which IP does Ansible SSH to? From a laptop OUTSIDE the VPC → PUBLIC IP. From a control
# box INSIDE the VPC → PRIVATE IP: the box SG only opens :22 to your admin CIDR, but the
# same SG's self-ingress lets VPC-internal traffic through, so private keeps it fast AND
# unblocked (public from inside the VPC times out). Auto-detect EC2 via IMDS; override
# with BENCH_INV_IP=public|private.
ip_kind="${BENCH_INV_IP:-auto}"
if [ "$ip_kind" = "auto" ]; then
  if tok=$(curl -fsS -m 1 -X PUT "http://169.254.169.254/latest/api/token" \
             -H "X-aws-ec2-metadata-token-ttl-seconds: 60" 2>/dev/null) \
     && curl -fsS -m 1 -H "X-aws-ec2-metadata-token: $tok" \
             "http://169.254.169.254/latest/meta-data/instance-id" >/dev/null 2>&1; then
    ip_kind="private"; else ip_kind="public"; fi
fi
[ "$ip_kind" = "private" ] && IP_COL=3 || IP_COL=2

# --- inventory.ini ---
{
  for role in mock nexus bifrost litellm kong portkey tensorzero loadtest control; do
    host_ip=$(field "$role" "$IP_COL"); priv=$(field "$role" 3); pub=$(field "$role" 2)
    [ -n "$host_ip" ] || continue
    echo "[$role]"
    # ansible_host = host_ip (private on a control box). Carry BOTH IPs as host vars:
    # private_ip for in-VPC service URLs, public_ip for browser-facing URLs (nexus OAuth).
    echo "$host_ip private_ip=$priv public_ip=$pub"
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

echo "✓ wrote $INV  (Ansible SSH target: $ip_kind IP)"
echo "✓ wrote $TARGETS"
echo "mock private IP: $(field mock 3)  (gateways forward here :3062)"
echo
echo "next: cd $ROOT/ansible && ansible-playbook -i inventory.ini site.yml"
