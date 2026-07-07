#!/usr/bin/env bash
# Interactive cost-saver: pick an AWS profile + region, list the rig's boxes, select
# one OR several, and stop / start / terminate them.
#
#   stop      frees the compute charge; the EBS volume persists; restart is fast — but
#             the PUBLIC IP changes, so re-run scripts/gen-inventory.sh after starting.
#             This is the right tool for "tested one box, shut it down to save cost".
#   terminate permanently deletes the box. NOTE: the boxes are CloudFormation-managed
#             (the gw-bench stack), so terminating one DRIFTS the stack — to bring it
#             back you re-create it via CFN (toggle its Deploy<Box> param), not by hand.
#             For a full teardown use ./down.sh instead.
#
# For scripted, role-based control (no menus) use scripts/box.sh.
#   scripts/boxes.sh
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STACK="${STACK:-gw-bench}"; REGION="${REGION:-us-east-1}"
# Reuse the operator's deploy.env (AWS_PROFILE / REGION / STACK) if present.
[ -f "$HERE/../deploy.env" ] && { set -a; . "$HERE/../deploy.env"; set +a; }

c(){ printf "\033[%sm%s\033[0m" "$1" "$2"; }
ok(){ echo "$(c 32 "✓") $*"; }; inf(){ echo "$(c 36 "•") $*"; }
warn(){ echo "$(c 33 "!") $*" >&2; }; die(){ echo "$(c 31 "✗") $*" >&2; exit 1; }
aws_(){ aws --region "$REGION" "$@"; }

# pick_one <title> <default> : "value|label" lines on stdin → numbered menu (stderr),
# chosen value (stdout). Enter = default.
pick_one(){
  local title="$1" def="${2:-}"; local -a vals=() labels=(); local v l
  while IFS='|' read -r v l; do
    [ -n "$v" ] || continue
    case " ${vals[*]:-} " in *" $v "*) continue ;; esac
    vals+=("$v"); labels+=("${l:-$v}")
  done
  [ "${#vals[@]}" -gt 0 ] || { echo "$def"; return 0; }
  { echo "$(c 1 "$title")"; local i mark
    for i in "${!vals[@]}"; do mark=""; { [ -n "$def" ] && [ "${vals[$i]}" = "$def" ]; } && mark=" $(c 32 '(current)')"
      printf "   %2d) %s%s\n" "$((i+1))" "${labels[$i]}" "$mark"; done; } >&2
  local ans; read -r -p "$(c 33 "?") choose 1-${#vals[@]}${def:+ (Enter=current)}: " ans </dev/tty || true
  [ -n "$ans" ] || { echo "${def:-${vals[0]}}"; return 0; }
  { [[ "$ans" =~ ^[0-9]+$ ]] && [ "$ans" -ge 1 ] && [ "$ans" -le "${#vals[@]}" ]; } || die "invalid selection '$ans'"
  echo "${vals[$((ans-1))]}"
}

# pick_many <title> : "value|label" lines on stdin → numbered menu; reads a space/comma
# list of numbers (or 'all'); echoes the chosen values, space-separated.
pick_many(){
  local title="$1"; local -a vals=() labels=(); local v l
  while IFS='|' read -r v l; do [ -n "$v" ] || continue; vals+=("$v"); labels+=("${l:-$v}"); done
  [ "${#vals[@]}" -gt 0 ] || return 0
  { echo "$(c 1 "$title")"; local i; for i in "${!vals[@]}"; do printf "   %2d) %s\n" "$((i+1))" "${labels[$i]}"; done; } >&2
  local ans; read -r -p "$(c 33 "?") select one or more (e.g. '1 3', or 'all'): " ans </dev/tty || true
  [ -n "$ans" ] || return 0
  if [ "$ans" = "all" ]; then printf '%s\n' "${vals[@]}"; return 0; fi
  local n out=""
  for n in $(echo "$ans" | tr ',' ' '); do
    case "$n" in *[!0-9]*|"") die "invalid selection '$n'";; esac
    { [ "$n" -ge 1 ] && [ "$n" -le "${#vals[@]}" ]; } || die "out of range: $n (1-${#vals[@]})"
    out="$out ${vals[$((n-1))]}"
  done
  echo "$out"
}

command -v aws >/dev/null || die "aws CLI not found."
# Profile
if [ -z "${AWS_PROFILE:-}" ]; then
  profs="$(aws configure list-profiles 2>/dev/null || true)"
  [ -n "$profs" ] && { AWS_PROFILE="$(printf '%s\n' "$profs" | sed 's/$/|/' | pick_one "AWS profile (which account):" "default")"; export AWS_PROFILE; }
fi
# Region
REGION="$(printf '%s\n' \
  'us-east-1|us-east-1 (N. Virginia)' 'us-east-2|us-east-2 (Ohio)' 'us-west-2|us-west-2 (Oregon)' \
  'eu-west-1|eu-west-1 (Ireland)' 'eu-central-1|eu-central-1 (Frankfurt)' 'ap-southeast-1|ap-southeast-1 (Singapore)' \
  "${REGION}|${REGION} (current)" | pick_one "AWS region:" "$REGION")"
acct="$(aws_ sts get-caller-identity --query Account --output text 2>/dev/null)" || die "AWS credentials not working for profile '${AWS_PROFILE:-default}'."
inf "account $acct  ·  region $REGION  ·  stack $STACK"

# List the stack's boxes (non-terminated)
rows="$(aws_ ec2 describe-instances \
  --filters "Name=tag:aws:cloudformation:stack-name,Values=$STACK" \
    "Name=instance-state-name,Values=pending,running,stopping,stopped" \
  --query 'Reservations[].Instances[].[InstanceId,Tags[?Key==`Role`]|[0].Value,InstanceType,State.Name,PublicIpAddress]' \
  --output text 2>/dev/null || true)"
[ -n "$rows" ] || die "no '$STACK' boxes (pending/running/stopped) in $acct/$REGION."
sel="$(printf '%s\n' "$rows" | awk -F'\t' '{print $1"|"$2"  "$1"  "$3"  ["$4"]  "$5}' | pick_many "boxes in $STACK — select to manage:")"
sel="$(echo "$sel" | xargs 2>/dev/null || true)"   # trim
[ -n "$sel" ] || die "nothing selected."
inf "selected: $sel"

# Action
act="$(printf '%s\n' \
  'stop|stop  — free compute, keep EBS, restartable (save cost between tests)' \
  'start|start — boot stopped boxes (public IPs change → re-run gen-inventory.sh)' \
  'terminate|TERMINATE — delete permanently (drifts the CFN stack; prefer ./down.sh for full teardown)' \
  | pick_one "action:" "stop")"

case "$act" in
  stop)
    read -r -p "$(c 33 "?") stop [$sel]? [y/N] " a </dev/tty || true; [[ "${a//[[:space:]]/}" =~ ^[Yy]([Ee][Ss])?$ ]] || die "aborted."
    aws_ ec2 stop-instances --instance-ids $sel --query 'StoppingInstances[].[InstanceId,CurrentState.Name]' --output text
    ok "stopping (compute charge freed; EBS kept)." ;;
  start)
    aws_ ec2 start-instances --instance-ids $sel >/dev/null
    aws_ ec2 wait instance-running --instance-ids $sel
    ok "started + running. Public IPs changed → re-run scripts/gen-inventory.sh." ;;
  terminate)
    warn "TERMINATE permanently deletes: $sel"
    warn "these are CloudFormation-managed (stack '$STACK') — terminating drifts the stack;"
    warn "recreate via the stack's Deploy<Box> param, or use ./down.sh for a clean full teardown."
    read -r -p "$(c 33 "?") type 'terminate' to confirm: " a </dev/tty || true; [ "$a" = "terminate" ] || die "aborted."
    aws_ ec2 terminate-instances --instance-ids $sel --query 'TerminatingInstances[].[InstanceId,CurrentState.Name]' --output text
    ok "terminating." ;;
  *) die "unknown action '$act'." ;;
esac
