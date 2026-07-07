#!/usr/bin/env bash
# restart.sh — restart each selected gateway's service so every run starts from
# a cold process (no warmed pools / GC heap / in-memory cache carried over from
# a prior run). Waits for the health endpoint before returning.
#
#   scripts/bench/restart.sh
set -euo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
load_env

# systemd unit name per gateway (built-in: nexus → nexus-ai-gateway, others → the role name).
svc_name() {
  case "$1" in
    nexus) echo "${SVC_nexus:-nexus-ai-gateway}" ;;
    *)     local v="SVC_$1"; echo "${!v:-$1}" ;;
  esac
}
# local readiness probe per gateway (path that returns 2xx when up).
ready_url() {
  local gw="$1" port; port="$(gw_port "$gw")"
  case "$gw" in
    nexus) echo "http://127.0.0.1:$port/healthz" ;;   # nexus ai-gateway health (/ready 404s)
    # kong: `/` on the PROXY port has no route → 404, which `curl -fsS` counts as failure, so the
    # probe would always time out (false "not ready" WARN, then proceed anyway). Probe the Admin
    # API /status instead (8001) — returns 200 once kong is up and its DB is reachable.
    kong)  echo "http://127.0.0.1:8001/status" ;;
    # agentgateway: `/` on the llm listener is a passthrough route (forwards to the mock,
    # which 404s), so probe its dedicated readiness server instead (:15021, default).
    agentgateway) echo "http://127.0.0.1:15021/healthz/ready" ;;
    *)     echo "http://127.0.0.1:$port/" ;;
  esac
}

for gw in $GATEWAY; do
  svc="$(svc_name "$gw")"
  inf "restart: $gw ($svc)"
  on "$gw" "sudo systemctl restart $svc"
  url="$(ready_url "$gw")"
  on "$gw" "for i in \$(seq 1 30); do curl -fsS -o /dev/null '$url' 2>/dev/null && exit 0; sleep 1; done; echo 'WARN: $gw not ready after 30s' >&2" \
    && ok "  $gw ready" || warn "  $gw did not become ready"
done
ok "restart complete for: $GATEWAY"
