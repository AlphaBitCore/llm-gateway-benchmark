#!/usr/bin/env bash
# Start / stop / locate a benchmark box by its Role tag, so gateways can be run
# one at a time (verify or test one, stop it, move on) to save cost. Stopping an
# instance frees the compute charge; the EBS volume persists, so starting it
# again is fast — but the PUBLIC IP changes, so re-run scripts/gen-inventory.sh
# after starting boxes (private IPs are retained, so gateway↔mock traffic is fine).
#
#   scripts/box.sh state                  # list every box: Role / state / public IP
#   scripts/box.sh stop <role>...         # stop one or more boxes
#   scripts/box.sh start <role>...        # start + wait until running
#   scripts/box.sh ip <role>              # print a box's current public IP
#
# Env: REGION (us-east-1), STACK (gw-bench), AWS_PROFILE (your shell default).
set -euo pipefail
REGION="${REGION:-us-east-1}"; STACK="${STACK:-gw-bench}"

ids_for() { # <role> -> instance id(s), any non-terminated state
  aws --region "$REGION" ec2 describe-instances \
    --filters "Name=tag:aws:cloudformation:stack-name,Values=$STACK" "Name=tag:Role,Values=$1" \
      "Name=instance-state-name,Values=pending,running,stopping,stopped" \
    --query "Reservations[].Instances[].InstanceId" --output text
}

cmd="${1:-state}"; shift || true
case "$cmd" in
  state)
    aws --region "$REGION" ec2 describe-instances \
      --filters "Name=tag:aws:cloudformation:stack-name,Values=$STACK" \
      --query "Reservations[].Instances[].[Tags[?Key=='Role']|[0].Value, State.Name, PublicIpAddress, PrivateIpAddress]" \
      --output text | sort ;;
  ip)
    [ $# -ge 1 ] || { echo "usage: box.sh ip <role>" >&2; exit 1; }
    aws --region "$REGION" ec2 describe-instances \
      --filters "Name=tag:aws:cloudformation:stack-name,Values=$STACK" "Name=tag:Role,Values=$1" \
        "Name=instance-state-name,Values=running" \
      --query "Reservations[].Instances[].PublicIpAddress" --output text ;;
  stop)
    [ $# -ge 1 ] || { echo "usage: box.sh stop <role>..." >&2; exit 1; }
    for r in "$@"; do
      ids="$(ids_for "$r")"; [ -n "$ids" ] || { echo "! no instance for role '$r'" >&2; continue; }
      aws --region "$REGION" ec2 stop-instances --instance-ids $ids \
        --query "StoppingInstances[].[InstanceId,CurrentState.Name]" --output text | sed "s/^/$r	/"
    done ;;
  start)
    [ $# -ge 1 ] || { echo "usage: box.sh start <role>..." >&2; exit 1; }
    all=""
    for r in "$@"; do
      ids="$(ids_for "$r")"; [ -n "$ids" ] || { echo "! no instance for role '$r'" >&2; continue; }
      aws --region "$REGION" ec2 start-instances --instance-ids $ids >/dev/null
      all="$all $ids"
    done
    [ -n "$all" ] && aws --region "$REGION" ec2 wait instance-running --instance-ids $all
    echo "started + running:$all" ;;
  *) echo "usage: box.sh {state|stop <role>...|start <role>...|ip <role>}" >&2; exit 1 ;;
esac
