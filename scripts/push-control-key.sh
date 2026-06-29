#!/usr/bin/env bash
# push-control-key.sh — add THIS box's SSH public key to ec2-user on EVERY rig box, so you
# can `ssh ec2-user@<ip>` with NO `-i <stack>.pem`. Run it ON the control box.
#
# Wraps the BENCH_SSH_PUBLIC_KEYS env + the common role's authorized_key task. APPEND-ONLY
# (exclusive: false) — the stack key pair's access is left untouched, so pem login still
# works too. Idempotent (re-running just re-asserts the same key). Only touches the common
# role (tag), so it does NOT reconfigure/restart the gateways.
#
#   scripts/push-control-key.sh                    # auto-find this box's key (or generate one)
#   PUBKEY=~/.ssh/mykey.pub scripts/push-control-key.sh
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
[ -f "$ROOT/ansible/inventory.ini" ] || {
  echo "no ansible/inventory.ini — run scripts/gen-inventory.sh first (it queries the CFN stack)"; exit 1; }

# Locate this box's public key; generate an ed25519 one if there is none. Use the SAME
# preference as gen-inventory.sh / control-ssh-setup.sh (id_ed25519 > id_ecdsa > id_rsa) and
# require the PRIVATE half too — so we authorize exactly the key gen-inventory will later
# offer as the IdentityFile (otherwise SSH would present a key the boxes never authorized).
PUB="${PUBKEY:-}"
if [ -z "$PUB" ]; then
  for c in id_ed25519 id_ecdsa id_rsa; do
    [ -f "$HOME/.ssh/$c" ] && [ -f "$HOME/.ssh/$c.pub" ] && { PUB="$HOME/.ssh/$c.pub"; break; }
  done
fi
if [ -z "$PUB" ] || [ ! -f "$PUB" ]; then
  echo "→ no SSH key on this box — generating ~/.ssh/id_ed25519"
  ssh-keygen -t ed25519 -N '' -f "$HOME/.ssh/id_ed25519"
  PUB="$HOME/.ssh/id_ed25519.pub"
fi

echo "→ distributing $PUB to ec2-user on every box (append-only; stack-key access unchanged)"
( cd "$ROOT/ansible" && BENCH_SSH_PUBLIC_KEYS="$(cat "$PUB")" \
    ansible-playbook -i inventory.ini site.yml --tags common )
echo "✓ done. You can now reach any box without a pem, e.g.:"
echo "    ssh ec2-user@\$(awk '/^\\[nexus\\]/{getline; print \$1}' \"$ROOT/ansible/inventory.ini\")"
echo "  (to persist across re-provisions, put BENCH_SSH_PUBLIC_KEYS=\"<this .pub contents>\" in deploy.env)"
