#!/usr/bin/env bash
# control-bootstrap.sh — one-time setup ON the control box, run right after `git clone`.
#
# Installs the pinned Ansible collections the playbook needs (ansible.posix /
# community.postgresql — without them site.yml dies on `ansible.posix.authorized_key:
# couldn't resolve module/action`) and writes the inventory using the control box's own
# SSH key. After this you provision straight from ansible/.
#
# Prereqs (do these once, from any machine with AWS creds):
#   - the control box exists                 → deploy.sh with DEPLOY_CONTROL=true (default)
#   - its key is authorized on the rig boxes → scripts/control-ssh-setup.sh
# The control box's IAM role (ControlRole, attached by the stack) already grants the EC2
# reads gen-inventory needs, so NO `aws configure` is required on the box.
#
#   scripts/control-bootstrap.sh
#   STACK=gw-bench REGION=us-east-1 scripts/control-bootstrap.sh
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
[ -f "$ROOT/deploy.env" ] && { set -a; . "$ROOT/deploy.env"; set +a; }
STACK="${STACK:-gw-bench}"
# Auto-detect region from the control box's own IMDS (same region as its stack) before falling back
# to us-east-1 — so itech (us-east-2) works without an explicit REGION= (see control-ssh-setup.sh).
if [ -z "${REGION:-}" ]; then
  _tok="$(curl -s -m 2 -X PUT 'http://169.254.169.254/latest/api/token' -H 'X-aws-ec2-metadata-token-ttl-seconds: 60' 2>/dev/null || true)"
  REGION="$(curl -s -m 2 ${_tok:+-H "X-aws-ec2-metadata-token: $_tok"} 'http://169.254.169.254/latest/meta-data/placement/region' 2>/dev/null || true)"
fi
REGION="${REGION:-us-east-1}"

# Does this box have the SSH key control-ssh-setup.sh authorized on the rig boxes? Mirror
# its selection (and gen-inventory.sh's): id_ed25519 > id_ecdsa > id_rsa > first other key
# pair. NOT hardcoded to id_ed25519 — control-ssh-setup reuses an existing key if present.
has_control_key() {
  local cand pub priv
  for cand in id_ed25519 id_ecdsa id_rsa; do
    [ -f "$HOME/.ssh/$cand" ] && [ -f "$HOME/.ssh/$cand.pub" ] && return 0
  done
  for pub in "$HOME"/.ssh/*.pub; do
    [ -e "$pub" ] || continue
    priv="${pub%.pub}"
    [ -f "$priv" ] && return 0
  done
  return 1
}

command -v ansible-galaxy >/dev/null || { echo "ansible-core not found — the control box UserData installs it; wait for cloud-init or: sudo dnf -y install ansible-core" >&2; exit 1; }
has_control_key || { echo "no usable SSH key in ~/.ssh — run scripts/control-ssh-setup.sh first (from a machine with AWS creds) so this box's key is generated + authorized" >&2; exit 1; }

# Long benchmark runs are launched detached (nohup … &). On systemd, when your LAST SSH
# session closes, logind tears down the user slice and STOPS user@<uid>.service — killing even
# nohup'd processes (nohup only blocks SIGHUP, not the slice teardown). Enable lingering so the
# user manager persists after logout and a detached run survives. Without this, a multi-hour
# run-tiers gets silently killed the moment you disconnect.
echo "→ enabling user lingering (so detached benchmark runs survive SSH logout)…"
sudo loginctl enable-linger "$(id -un)" 2>/dev/null || echo "  ! could not enable-linger (need sudo) — long runs may die on logout; run: sudo loginctl enable-linger $(id -un)"

echo "→ installing pinned Ansible collections (AL2023 ansible-core 2.15-compatible)…"
ansible-galaxy collection install -r "$ROOT/ansible/requirements.yml"

echo "→ generating inventory from stack '$STACK' (control box's own key → private IPs)…"
# KEY arg omitted on purpose: on EC2 gen-inventory auto-detects the control box's own key
# (id_ed25519/id_ecdsa/id_rsa/…). Region goes through AWS_REGION so the empty $2 slot still
# triggers that key default.
AWS_REGION="$REGION" "$ROOT/scripts/gen-inventory.sh" "$STACK"

cat <<NEXT

✓ control box ready. Provision from the ansible dir, e.g.:
    cd $ROOT/ansible
    ansible all -m ping -o                                    # connectivity check
    ansible-playbook site.yml --limit mock,bifrost,loadtest   # a subset
    ansible-playbook site.yml                                 # the whole matrix
NEXT
