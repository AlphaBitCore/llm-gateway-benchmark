#!/bin/bash
# Build the Ansible inventory + loadtest targets from a deployed CloudFormation stack.
# Reads EC2 instances tagged Role=<role> (set by the template) and emits:
#   ansible/inventory.ini      (per-role groups, public IP for SSH, private_ip var)
#   ansible/host_targets.env   (private IP:port + model per gateway, for run-matrix.sh)
#
# Usage: scripts/gen-inventory.sh <stack-name> <ssh-key.pem> [aws-region]
set -euo pipefail

# Are we running ON an EC2 box (i.e. the control box) — checked via IMDSv2. Drives two
# defaults below: which SSH key Ansible uses, and whether the inventory targets private IPs.
is_ec2() {
  local tok
  tok=$(curl -fsS -m 1 -X PUT "http://169.254.169.254/latest/api/token" \
          -H "X-aws-ec2-metadata-token-ttl-seconds: 60" 2>/dev/null) || return 1
  curl -fsS -m 1 -H "X-aws-ec2-metadata-token: $tok" \
          "http://169.254.169.254/latest/meta-data/instance-id" >/dev/null 2>&1
}

# Echo the control box's own SSH private key — the SAME one scripts/control-ssh-setup.sh
# chose and authorized on every rig box (so SSH offers a key the boxes actually accept).
# Mirror its selection EXACTLY: prefer id_ed25519 > id_ecdsa > id_rsa, else the first other
# ~/.ssh key that still has both halves. Echo nothing (return 1) if the box has no key.
pick_control_key() {
  local cand priv pub
  for cand in id_ed25519 id_ecdsa id_rsa; do
    [ -f "$HOME/.ssh/$cand" ] && [ -f "$HOME/.ssh/$cand.pub" ] && { echo "$HOME/.ssh/$cand"; return 0; }
  done
  for pub in "$HOME"/.ssh/*.pub; do
    [ -e "$pub" ] || continue
    priv="${pub%.pub}"
    [ -f "$priv" ] && { echo "$priv"; return 0; }
  done
  return 1
}

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# Fall back to deploy.env for STACK/REGION so `gen-inventory.sh` with no args works and, crucially,
# uses the RIGHT region (a wrong-region default silently yields an empty inventory — every play then
# "no hosts matched"). Explicit args still win.
[ -f "$ROOT/deploy.env" ] && . "$ROOT/deploy.env"
STACK="${1:-${STACK:?usage: gen-inventory.sh <stack-name> [ssh-key] [region]  (or set STACK in deploy.env)}}"
# Region: explicit arg/env → the box's own IMDS region (control box == its stack's region; itech is
# us-east-2, ABC us-east-1) → us-east-1 last resort.
if [ -z "${3:-}" ] && [ -z "${REGION:-}" ] && [ -z "${AWS_REGION:-}" ]; then
  _tok=$(curl -fsS -m 2 -X PUT "http://169.254.169.254/latest/api/token" -H "X-aws-ec2-metadata-token-ttl-seconds: 60" 2>/dev/null || true)
  REGION=$(curl -fsS -m 2 ${_tok:+-H "X-aws-ec2-metadata-token: $_tok"} "http://169.254.169.254/latest/meta-data/placement/region" 2>/dev/null || true)
fi
REGION="${3:-${REGION:-${AWS_REGION:-us-east-1}}}"
INV="$ROOT/ansible/inventory.ini"
TARGETS="$ROOT/ansible/host_targets.env"

# The SSH key Ansible logs in with. Off-box (a laptop) you MUST pass the stack .pem as $2.
# ON the control box, default to the key scripts/control-ssh-setup.sh picked there and
# authorized on every rig box (id_ed25519 / id_ecdsa / id_rsa / …) — so the stack .pem need
# not be copied over. NOT hardcoded to id_ed25519: control-ssh-setup reuses an existing key
# if the box already had one, so we resolve the same one here via pick_control_key.
KEY="${2:-}"
if [ -z "$KEY" ]; then
  is_ec2 && KEY="$(pick_control_key || true)"
  if [ -z "$KEY" ]; then
    echo "ssh key required: gen-inventory.sh <stack-name> <ssh-key.pem> [region]" >&2
    echo "  (on the control box, run scripts/control-ssh-setup.sh first so its key exists + is authorized)" >&2
    exit 1
  fi
fi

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
  if is_ec2; then ip_kind="private"; else ip_kind="public"; fi
fi
[ "$ip_kind" = "private" ] && IP_COL=3 || IP_COL=2

# VPC CIDR — written into the inventory and consumed by the datastore role's pg_hba (dedicated DB
# boxes accept the gateway over the private network) and the mock's IPAddressAllow. RESOLVE it from
# the ACTUAL VPC of the deployed boxes, not a hardcoded group_vars default: a stack may sit in any
# VPC (these boxes are 172.33.x, not 10.0.0.0/16), and a wrong CIDR makes pg_hba reject the gateway.
# The SG is the real 5432 boundary (intra-SG only), so allowing the whole VPC CIDR here is safe.
# VPC_CIDR env overrides the lookup.
if [ -z "${VPC_CIDR:-}" ]; then
  _vpc=$(aws ec2 describe-instances --region "$REGION" \
    --filters "Name=tag:aws:cloudformation:stack-name,Values=$STACK" "Name=instance-state-name,Values=running" \
    --query 'Reservations[0].Instances[0].VpcId' --output text 2>/dev/null)
  [ -n "$_vpc" ] && [ "$_vpc" != "None" ] && VPC_CIDR=$(aws ec2 describe-vpcs --region "$REGION" \
    --vpc-ids "$_vpc" --query 'Vpcs[0].CidrBlock' --output text 2>/dev/null)
fi

# --- inventory.ini ---
{
  # NOTE: 'control' is deliberately NOT here — the control box is the orchestrator, not a
  # managed host. Adding it would pull it into site.yml's `hosts: all` common play (and it
  # can't SSH to itself), so it stays out of the provisioning inventory.
  # *-db = dedicated PostgreSQL boxes (Audit-Endurance spec §2). Emitted as their own inventory
  # groups so Ansible provisions PG on them (--tags <gw>-db) and the gateway roles resolve their
  # DB private IP via hostvars[groups['<gw>-db'][0]].private_ip; bench fault-injection SSHes them.
  for role in mock nexus bifrost litellm kong portkey tensorzero agentgateway loadtest \
              nexus-db bifrost-db litellm-db agentgateway-db kong-db tensorzero-db; do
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
  # VPC CIDR (resolved above from the live VPC) — pg_hba on the DB boxes + the mock's IPAddressAllow.
  if [ -n "${VPC_CIDR:-}" ] && [ "$VPC_CIDR" != "None" ]; then
    echo "vpc_cidr=$VPC_CIDR"
  else
    echo "⚠ could not resolve the VPC CIDR — dedicated-DB pg_hba + mock may reject the gateways. Set VPC_CIDR and re-run." >&2
  fi
} > "$INV"

# --- host_targets.env (private IPs — same-subnet, low latency) ---
{
  echo "NEXUS=$(field nexus 3):3050;            NEXUS_MODEL=mock-gpt-4o"
  echo "BIFROST=$(field bifrost 3):8080;        BIFROST_MODEL=mock-provider/mock-gpt-4o"
  echo "LITELLM=$(field litellm 3):4000;        LITELLM_MODEL=mock-gpt-4o"
  echo "KONG=$(field kong 3):8000;              KONG_MODEL=mock-gpt-4o"
  echo "PORTKEY=$(field portkey 3):8787;        PORTKEY_MODEL=mock-gpt-4o"
  echo "TENSORZERO=$(field tensorzero 3):3000;  TENSORZERO_MODEL=tensorzero::model_name::mock-gpt-4o"
  echo "AGENTGATEWAY=$(field agentgateway 3):8090;  AGENTGATEWAY_MODEL=mock-gpt-4o"
  # Dedicated PG boxes (spec §2): PRIVATE IP:5432. Empty when that gateway's DB box isn't
  # deployed. Gateway roles point their connection string here; bench fault-injection stops PG here.
  echo "NEXUS_DB=$(field nexus-db 3):5432"
  echo "BIFROST_DB=$(field bifrost-db 3):5432"
  echo "LITELLM_DB=$(field litellm-db 3):5432"
  echo "AGENTGATEWAY_DB=$(field agentgateway-db 3):5432"
  echo "KONG_DB=$(field kong-db 3):5432"
  echo "TENSORZERO_DB=$(field tensorzero-db 3):8123"   # ClickHouse HTTP
} > "$TARGETS"

echo "✓ wrote $INV  (Ansible SSH target: $ip_kind IP)"
echo "✓ wrote $TARGETS"
echo "mock private IP: $(field mock 3)  (gateways forward here :3062)"
echo
echo "next: cd $ROOT/ansible && ansible-playbook -i inventory.ini site.yml"
