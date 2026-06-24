#!/usr/bin/env bash
# Shared helpers for the benchmark orchestration scripts. Sourced, not run.
# Everything drives the boxes over SSH using the Ansible inventory that
# scripts/gen-inventory.sh generates from the CloudFormation stack — so the
# control machine needs only the SSH key, never a foothold on the boxes.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
INVENTORY="${INVENTORY:-$ROOT/ansible/inventory.ini}"
BENCH_DIR="$ROOT/scripts/bench"

c()  { printf '\033[%sm%s\033[0m' "$1" "$2"; }
inf()  { echo "$(c '1;34' '»') $*"; }
ok()   { echo "$(c '1;32' '✓') $*"; }
warn() { echo "$(c '1;33' '!') $*" >&2; }
die()  { echo "$(c '1;31' '✗') $*" >&2; exit 1; }

[ -f "$INVENTORY" ] || die "inventory not found: $INVENTORY  (run scripts/gen-inventory.sh first)"

# --- inventory parsing (portable awk; no bash-4 assoc arrays) ---------------
# inv_pub  <role>  -> first host line's public IP under [role]
# inv_priv <role>  -> that host's private_ip= value
inv_pub()  { awk -v r="[$1]" '$0==r{f=1;next} /^\[/{f=0} f&&NF{print $1; exit}' "$INVENTORY"; }
inv_priv() { awk -v r="[$1]" '$0==r{f=1;next} /^\[/{f=0} f&&NF{for(i=1;i<=NF;i++)if($i~/^private_ip=/){sub(/^private_ip=/,"",$i);print $i;exit}}' "$INVENTORY"; }
_invvar()  { awk -v k="$1" -F= '$0=="["{next} $1==k{print $2; exit}' "$INVENTORY"; }

SSH_USER="$(_invvar ansible_user)";              SSH_USER="${SSH_USER:-ec2-user}"
SSH_KEY="$(_invvar ansible_ssh_private_key_file)"
[ -n "$SSH_KEY" ] || die "ansible_ssh_private_key_file missing from $INVENTORY"
SSH_KEY="${SSH_KEY/#\~/$HOME}"
SSH_OPTS=(-i "$SSH_KEY" -o StrictHostKeyChecking=no -o ConnectTimeout=10 -o BatchMode=yes)

# on <role> <cmd...>  — run a command on that role's box over SSH
on() {
  local role="$1"; shift
  local host; host="$(inv_pub "$role")"
  [ -n "$host" ] || die "role '$role' not in inventory — is it deployed?"
  ssh "${SSH_OPTS[@]}" "$SSH_USER@$host" "$@"
}

# pull <role> <remote-path> <local-path>
pull() {
  local role="$1" rem="$2" loc="$3"
  local host; host="$(inv_pub "$role")"
  scp "${SSH_OPTS[@]}" "$SSH_USER@$host:$rem" "$loc"
}

# push <role> <local-path> <remote-path>
push() {
  local role="$1" loc="$2" rem="$3"
  local host; host="$(inv_pub "$role")"
  scp "${SSH_OPTS[@]}" "$loc" "$SSH_USER@$host:$rem"
}

# load bench.env (config + credentials). Required before most scripts.
load_env() {
  local envf="${BENCH_ENV:-$BENCH_DIR/bench.env}"
  # Auto-create from the example on first run (the defaults work against the mock; edit it
  # only to change credentials/VKs). gitignored, so this never commits secrets.
  if [ ! -f "$envf" ] && [ -f "$BENCH_DIR/bench.env.example" ]; then
    cp "$BENCH_DIR/bench.env.example" "$envf"
    warn "no bench.env — created it from bench.env.example (defaults; edit to set credentials)"
  fi
  [ -f "$envf" ] || die "config not found: $envf  (copy bench.env.example → bench.env)"
  # shellcheck disable=SC1090
  set -a; . "$envf"; set +a
  : "${GATEWAYS:?GATEWAYS not set in bench.env}"
}

# confirm <question> : y/N. Auto-yes when BENCH_ASSUME_YES=1 (so bench.sh can confirm
# ONCE up front and run the sub-scripts non-interactively).
confirm() {
  [ "${BENCH_ASSUME_YES:-0}" = "1" ] && return 0
  local a; read -r -p "$(c '1;33' '?') $1 [y/N] " a </dev/tty || true
  [[ "$a" =~ ^[Yy]$ ]]
}

# preflight : establish + SHOW which AWS account/region these inventory targets live
# in, and cross-check that the inventory's hosts actually belong to it — so a stale or
# wrong inventory.ini can't silently send a destructive op (clean.sh TRUNCATE) at the
# wrong environment. AWS profile/region come from deploy.env (or the shell). Read-only.
preflight() {
  [ -f "$ROOT/deploy.env" ] && { set -a; . "$ROOT/deploy.env"; set +a; }
  [ -n "${AWS_PROFILE:-}" ] && export AWS_PROFILE
  local region="${REGION:-${AWS_REGION:-us-east-1}}"
  local acct; acct="$(aws --region "$region" sts get-caller-identity --query Account --output text 2>/dev/null || echo '?')"
  inf "AWS context — profile=${AWS_PROFILE:-default}  region=$region  account=$acct"
  # Can we query EC2 from HERE? The bench boxes' instance role is SSM-only (no
  # ec2:DescribeInstances), so the ownership cross-check only runs where it's allowed
  # (e.g. the control machine). Elsewhere we just show the targets — no false alarm.
  local can_verify=0
  aws --region "$region" ec2 describe-instances --max-items 1 >/dev/null 2>&1 && can_verify=1
  local r priv line="" miss=0
  for r in $GATEWAYS; do
    priv="$(inv_priv "$r")"; [ -n "$priv" ] || { warn "  $r: no private_ip in inventory"; miss=1; continue; }
    line="$line  $r=$(inv_pub "$r")($priv)"
    if [ "$can_verify" = 1 ]; then
      aws --region "$region" ec2 describe-instances \
        --filters "Name=private-ip-address,Values=$priv" "Name=instance-state-name,Values=running,stopping,stopped,pending" \
        --query 'Reservations[].Instances[].InstanceId' --output text 2>/dev/null | grep -q . \
        || { warn "  target $r ($priv) NOT found in account $acct / $region"; miss=1; }
    fi
  done
  inf "targets (inventory.ini):$line"
  if [ "$can_verify" = 0 ]; then
    inf "  (ownership cross-check skipped — no ec2:DescribeInstances in this context)"
  elif [ "$miss" != 0 ]; then
    warn "↑ some targets don't belong to $acct/$region — STALE or WRONG inventory? (re-run gen-inventory.sh against the right stack)"
  fi
}

# indirection helper: cfg <PREFIX> <gateway> [default]  -> $PREFIX_<gateway>
cfg() { local v="${1}_${2}"; echo "${!v:-${3:-}}"; }

# the model / port / request-path each gateway expects (from bench.env)
gw_model() { cfg MODEL "$1" "${MOCK_MODEL:-mock-gpt-4o}"; }
gw_port()  { cfg PORT  "$1"; }
# cfg joins prefix+'_'+gw, so the prefix is bare "PATH" → looks up PATH_<gw>
# (matching bench.env). A trailing-underscore prefix would yield PATH__<gw> and
# silently fall back to the default path — wrong for gateways like TensorZero
# whose path is /openai/v1/chat/completions.
gw_path()  { cfg PATH "$1" "/v1/chat/completions"; }

# resolve the auth bearer for a gateway. "auto" on nexus → mint/read the VK on
# the box; otherwise the literal value (the mock upstream ignores the key, but
# the gateways still require one to be present).
gw_auth() {
  local gw="$1" a; a="$(cfg AUTH "$gw" "${AUTH_default:-Bearer sk-bench}")"
  if [ "$a" = "auto" ]; then
    [ "$gw" = "nexus" ] || die "AUTH_$gw=auto only supported for nexus"
    local vk; vk="$(on nexus 'sudo cat /etc/nexus/bench-vk' 2>/dev/null || true)"
    [ -n "$vk" ] || die "nexus VK not found at /etc/nexus/bench-vk — provision nexus first"
    echo "Bearer $vk"
  else
    echo "$a"
  fi
}
