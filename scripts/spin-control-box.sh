#!/usr/bin/env bash
# spin-control-box.sh — create (or find) a small in-VPC control box to drive deploys and
# benchmarks from, instead of a laptop on a slow link. It lands in the SAME subnet / SG /
# AMI as the rig stack — all DISCOVERED from CloudFormation, nothing hardcoded — so it
# reaches the gateway boxes over the private network. It boots with git + ansible-core
# installed; you then clone the repo and `ansible-galaxy install -r ansible/requirements.yml`.
#
# Reproducible + idempotent: if a box tagged <stack>-control already exists it prints that
# one instead of launching a duplicate. Reads deploy.env (STACK / REGION / KEY_NAME /
# AWS_PROFILE), overridable inline.
#
#   scripts/spin-control-box.sh
#   STACK=gw-bench KEY_NAME=llm-bench-key CONTROL_TYPE=t3.large scripts/spin-control-box.sh
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
[ -f "$ROOT/deploy.env" ] && . "$ROOT/deploy.env"

STACK="${STACK:-gw-bench}"                         # default like control-bootstrap.sh; override for a non-default stack
REGION="${REGION:-us-east-1}"
KEY_NAME="${KEY_NAME:?set KEY_NAME — the EC2 key pair, same one the rig uses}"
TYPE="${CONTROL_TYPE:-t3.large}"
NAME="${CONTROL_NAME:-${STACK}-control}"
aws_() { aws --region "$REGION" "$@"; }

ip_of() { aws_ ec2 describe-instances --instance-ids "$1" \
  --query 'Reservations[0].Instances[0].{Pub:PublicIpAddress,Priv:PrivateIpAddress}' --output text; }

# Already there? Don't duplicate.
existing="$(aws_ ec2 describe-instances \
  --filters "Name=tag:Name,Values=$NAME" "Name=instance-state-name,Values=pending,running,stopping,stopped" \
  --query 'Reservations[].Instances[0].InstanceId' --output text 2>/dev/null | tr '\t' '\n' | sed '/^$/d;/None/d' | head -1)"
if [ -n "$existing" ]; then
  echo "control box already exists: $existing  ($(ip_of "$existing"))"
  echo "(terminate it to recreate: aws ec2 terminate-instances --region $REGION --instance-ids $existing)"
  exit 0
fi

# Discover the network from the live stack — no subnet/SG/AMI hardcoded.
read -r SUBNET SG AMI <<EOF
$(aws_ ec2 describe-instances \
  --filters "Name=tag:aws:cloudformation:stack-name,Values=$STACK" "Name=instance-state-name,Values=running" \
  --query 'Reservations[0].Instances[0].[SubnetId,SecurityGroups[0].GroupId,ImageId]' --output text)
EOF
[ -n "${SUBNET:-}" ] && [ "$SUBNET" != "None" ] || { echo "no running instance in stack '$STACK' to copy subnet/SG/AMI from"; exit 1; }
echo "→ launching $NAME ($TYPE) in subnet=$SUBNET sg=$SG ami=$AMI key=$KEY_NAME"

UD="$(mktemp)"; trap 'rm -f "$UD"' EXIT
cat > "$UD" <<'UDEOF'
#!/bin/bash
set -x
dnf install -y git ansible-core rsync tar unzip jq
echo "control box base ready: git=$(git --version), ansible=$(ansible --version | head -1)" > /var/log/control-bootstrap.log
# Collections are installed from the repo's pinned requirements after you clone:
#   ansible-galaxy collection install -r ansible/requirements.yml
UDEOF

IID="$(aws_ ec2 run-instances \
  --image-id "$AMI" --instance-type "$TYPE" --key-name "$KEY_NAME" \
  --subnet-id "$SUBNET" --security-group-ids "$SG" --associate-public-ip-address \
  --block-device-mappings '[{"DeviceName":"/dev/xvda","Ebs":{"VolumeType":"gp3","VolumeSize":30,"DeleteOnTermination":true}}]' \
  --user-data "file://$UD" \
  --tag-specifications "ResourceType=instance,Tags=[{Key=Name,Value=$NAME},{Key=role,Value=ansible-control}]" \
  --query 'Instances[0].InstanceId' --output text)"
echo "launched: $IID — waiting for running…"
aws_ ec2 wait instance-running --instance-ids "$IID"
PUB="$(aws_ ec2 describe-instances --instance-ids "$IID" --query 'Reservations[0].Instances[0].PublicIpAddress' --output text)"

cat <<NEXT

✓ control box up: $IID  public IP $PUB

next (one-time setup on the control box):
  ssh -i ~/.ssh/${KEY_NAME}.pem ec2-user@$PUB
  # bring this same private key over (used to SSH the gateway boxes):
  #   scp -i ~/.ssh/${KEY_NAME}.pem ~/.ssh/${KEY_NAME}.pem ec2-user@$PUB:~/.ssh/ && chmod 600 ~/.ssh/${KEY_NAME}.pem
  git clone git@github.com:AlphaBitCore/llm-gateway-benchmark.git llm-gateway-benchmark && cd llm-gateway-benchmark
  ansible-galaxy collection install -r ansible/requirements.yml   # AL2023-compatible, pinned
  aws configure                                                   # creds to read the stack
  scripts/gen-inventory.sh $STACK ~/.ssh/${KEY_NAME}.pem $REGION   # auto-writes private IPs in-VPC
  cd ansible && ansible all -m ping -o                            # verify connectivity
NEXT
