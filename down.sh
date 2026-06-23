#!/usr/bin/env bash
# Tear the rig down. Deletes the benchmark stack (and the network stack, if this
# script created one). Nothing persists except the IaC in git.
#
#   ./down.sh            # delete STACK (and its network stack if present)
#   STACK=foo ./down.sh  # target a different stack
#
set -euo pipefail
REGION="${REGION:-us-east-1}"
STACK="${STACK:-gw-bench}"
NET_STACK="${NET_STACK:-${STACK}-net}"
ASSUME_YES="${ASSUME_YES:-0}"

c(){ printf "\033[%sm%s\033[0m" "$1" "$2"; }
del() { # <stack>
  aws cloudformation describe-stacks --region "$REGION" --stack-name "$1" >/dev/null 2>&1 || return 0
  echo "$(c 36 "•") deleting stack '$1'…"
  aws cloudformation delete-stack --region "$REGION" --stack-name "$1"
  aws cloudformation wait stack-delete-complete --region "$REGION" --stack-name "$1"
  echo "$(c 32 "✓") deleted '$1'"
}

if [ "$ASSUME_YES" != "1" ]; then
  read -r -p "$(c 33 "?") delete stack '$STACK' in $REGION? [y/N] " a </dev/tty || true
  [[ "$a" =~ ^[Yy]$ ]] || { echo "aborted."; exit 1; }
fi
del "$STACK"
del "$NET_STACK"
