#!/usr/bin/env bash
# set-ebs-throughput.sh — apply gp3 root-volume THROUGHPUT to every box in a stack.
#
# Why a script (not CloudFormation): AWS::EC2::Instance's Ebs block device mapping has
# no `Throughput` property — only AWS::EC2::Volume and LaunchTemplate do — so the stack
# sets size + IOPS at launch and this reconciles gp3 throughput afterwards. modify-volume
# is ONLINE (no downtime, no data loss; the volume goes modifying->optimizing->completed
# while staying attached). Idempotent: a volume already at the target is skipped. AWS
# allows one modify per volume per 6h, so this is safe to re-run.
#
# Honors the binding rule (reproducible, committed) and reads the same deploy.env as
# deploy.sh. Uses AWS_PROFILE from the environment (deploy.sh exports it).
#
#   scripts/set-ebs-throughput.sh <stack> [throughput-MiBps]
#   REGION=us-east-1 AWS_PROFILE=default scripts/set-ebs-throughput.sh gw-bench 1000
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
[ -f "$ROOT/deploy.env" ] && . "$ROOT/deploy.env"   # optional: REGION / VOLUME_THROUGHPUT / AWS_PROFILE

STACK="${1:?usage: set-ebs-throughput.sh <stack> [throughput-MiBps]}"
TPUT="${2:-${VOLUME_THROUGHPUT:-1000}}"
REGION="${REGION:-us-east-1}"
aws_() { aws --region "$REGION" "$@"; }

echo "→ reconciling gp3 throughput to ${TPUT} MiB/s for stack '$STACK' (region $REGION, profile ${AWS_PROFILE:-default})"

# Root volume of every instance tagged with this stack (running or stopped).
# (bash 3.2 on macOS has no `mapfile`, so build the array with a read loop.)
vols=()
while IFS= read -r line; do
  [ -n "$line" ] && vols+=("$line")
done < <(aws_ ec2 describe-instances \
  --filters "Name=tag:aws:cloudformation:stack-name,Values=$STACK" \
            "Name=instance-state-name,Values=pending,running,stopping,stopped" \
  --query 'Reservations[].Instances[].BlockDeviceMappings[0].Ebs.VolumeId' --output text | tr '\t' '\n')

[ "${#vols[@]}" -gt 0 ] || { echo "  no instances found for stack '$STACK' — nothing to do"; exit 0; }

rc=0
for v in "${vols[@]}"; do
  read -r cur iops < <(aws_ ec2 describe-volumes --volume-ids "$v" \
        --query 'Volumes[0].[Throughput,Iops]' --output text 2>/dev/null || echo '? ?')
  if [ "$cur" = "$TPUT" ]; then
    echo "  $v already at ${TPUT} MiB/s — skip"
    continue
  fi
  # gp3 caps throughput at IOPS/4 (and 1000 MiB/s). A low-IOPS volume — e.g. the control
  # box's plain gp3 at 3000 IOPS (max 750) — can't take the high target; skip it, not an
  # error, so a stack with mixed-tier volumes still exits 0.
  case "$iops" in ''|*[!0-9]*) ;; *)
    if [ "$((iops / 4))" -lt "$TPUT" ]; then
      echo "  $v IOPS=$iops caps gp3 throughput at $((iops / 4)) MiB/s < ${TPUT} — skip (plain-gp3 box)"
      continue
    fi ;;
  esac
  if aws_ ec2 modify-volume --volume-id "$v" --throughput "$TPUT" \
       --query 'VolumeModification.ModificationState' --output text >/dev/null 2>&1; then
    echo "  $v  ${cur} -> ${TPUT} MiB/s  (modifying; online, no downtime)"
  else
    echo "  ! $v  modify failed (recent modify within 6h? or missing ec2:ModifyVolume) — left at ${cur}"
    rc=1
  fi
done

echo "→ done (volumes optimize in the background; performance is available once state reaches optimizing)"
exit $rc
