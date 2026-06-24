#!/usr/bin/env bash
# health.sh — pre-flight gate: confirm each selected gateway is UP and actually
# routing to the shared mock (returns the mock signature `chatcmpl-llm-mock`, or a
# valid completion for TensorZero which rewrites the response id). Runs from the
# control machine and probes each gateway ON ITS OWN BOX (127.0.0.1) over SSH, so it
# needs no inter-box SSH. Each gateway uses its own routing (Bifrost's model form,
# Portkey's headers, TensorZero's model string + path) — mirrors the role smokes.
#
#   scripts/bench/health.sh
set -euo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
load_env

fail=0
mock_priv="$(inv_priv mock)"

probe() { # <role> <curl-args...> ; echoes the response body
  local gw="$1"; shift
  on "$gw" "curl -s -m 12 $*" 2>/dev/null || true
}

health_gw() {
  local gw="$1" port path model auth resp ok_sig
  port="$(gw_port "$gw")"; path="$(gw_path "$gw")"; model="$(gw_model "$gw")"; auth="$(gw_auth "$gw")"
  local url="http://127.0.0.1:$port$path"
  local body
  case "$gw" in
    portkey)
      # Portkey routes by header, not a static config; point it at the mock.
      resp="$(probe "$gw" "-XPOST '$url' \
        -H 'Authorization: $auth' -H 'Content-Type: application/json' \
        -H 'x-portkey-provider: openai' -H 'x-portkey-custom-host: http://$mock_priv:${MOCK_PORT:-3062}/v1' \
        -d '{\"model\":\"$model\",\"messages\":[{\"role\":\"user\",\"content\":\"health\"}],\"max_tokens\":8}'")" ;;
    *)
      resp="$(probe "$gw" "-XPOST '$url' \
        -H 'Authorization: $auth' -H 'Content-Type: application/json' \
        -d '{\"model\":\"$model\",\"messages\":[{\"role\":\"user\",\"content\":\"health\"}],\"max_tokens\":8}'")" ;;
  esac
  # TensorZero wraps the upstream response with its own id, so it can't carry the
  # mock signature — accept a valid completion instead.
  if [ "$gw" = "tensorzero" ]; then
    printf '%s' "$resp" | grep -q '"choices"' \
      && ok "  $gw healthy (routes to mock; id rewritten)" \
      || { warn "  $gw UNHEALTHY: $(printf '%s' "$resp" | head -c 160)"; fail=1; }
  else
    printf '%s' "$resp" | grep -q 'chatcmpl-llm-mock' \
      && ok "  $gw healthy (chatcmpl-llm-mock)" \
      || { warn "  $gw UNHEALTHY: $(printf '%s' "$resp" | head -c 160)"; fail=1; }
  fi
}

inf "health check: $GATEWAYS (each must route to the shared mock)"
for gw in $GATEWAYS; do health_gw "$gw"; done
[ "$fail" = 0 ] || die "one or more gateways are not healthy — fix before benchmarking (see above)"
ok "all selected gateways healthy"
