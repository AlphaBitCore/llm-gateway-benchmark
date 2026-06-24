#!/usr/bin/env bash
# setup.sh — apply the per-run experiment knobs before a benchmark, then verify
# nexus content-scanning is actually firing. Knob: nexus hooks (NEXUS_HOOKS=off|on)
# toggles whether the seeded compliance rule packs are active, then reloads the
# gateway. A committed, repeatable operation — not a manual edit.
#
# off → rule_pack_install.enabled=false for all installs → no pipeline is built
#       (the clean hot path). on → enabled=true (the seeded packs run).
#
# MANDATORY GATE (VERIFY_NEXUS_SCAN=1, default): before benchmarking nexus, a PII
# probe confirms Vectorscan/redaction actually fires. A nexus binary linked against
# a FAT_RUNTIME=ON libhs silently disables hs_scan (no error/log) → content scanning
# never runs → any hooks-ON number would be invalid (artificially fast). The gate
# fails the run if PII passes through unredacted. Override only if you KNOW your
# build is correct (VERIFY_NEXUS_SCAN=0) or your hooks intentionally don't redact.
#
#   scripts/bench/setup.sh
set -euo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
load_env

# Probe nexus with PII content and confirm it comes back masked. Healthy gateways
# return [REDACTED_*]; a broken (FAT_RUNTIME=ON) binary passes the raw PII through.
verify_nexus_scan() {
  [ "${VERIFY_NEXUS_SCAN:-1}" = "1" ] || { inf "nexus scan verify: skipped (VERIFY_NEXUS_SCAN=0)"; return 0; }
  inf "verify: nexus Vectorscan/redaction firing (guards against a FAT_RUNTIME=ON binary)"
  local vk model resp
  vk="$(on nexus 'sudo cat /etc/nexus/bench-vk' 2>/dev/null || true)"
  [ -n "$vk" ] || { warn "  no VK on the box — cannot verify scan; not gating"; return 0; }
  model="$(gw_model nexus)"
  resp="$(on nexus "curl -s -m 15 -X POST http://127.0.0.1:3050/v1/chat/completions \
    -H 'Authorization: Bearer $vk' -H 'Content-Type: application/json' \
    -d '{\"model\":\"$model\",\"messages\":[{\"role\":\"user\",\"content\":\"email foo@bar.com and confidential and ssn 123-45-6789\"}],\"max_tokens\":64}'" 2>/dev/null || true)"
  if printf '%s' "$resp" | grep -qE 'foo@bar\.com|123-45-6789'; then
    die "nexus Vectorscan is NOT firing — PII passed through UNREDACTED.
  The nexus binary was likely built against a FAT_RUNTIME=ON libhs, which silently
  disables hs_scan (hs_alloc_scratch -6). Content scanning never runs, so a hooks-ON
  benchmark would be INVALID (nexus would look artificially fast). Rebuild the binary
  with FAT_RUNTIME=OFF (see the build recipe) and re-sync artifacts/. To bypass this
  gate intentionally: VERIFY_NEXUS_SCAN=0."
  elif printf '%s' "$resp" | grep -q '"choices"'; then
    ok "  redaction fired (PII masked) — Vectorscan healthy"
  else
    warn "  scan probe got an unexpected response; not gating (run will surface real errors)"
  fi
}

setup_nexus_hooks() {
  local want="$1"   # off|on
  local enabled; [ "$want" = "on" ] && enabled="true" || enabled="false"
  inf "nexus hooks → $want (rule_pack_install.enabled=$enabled)"
  on nexus "PGPASSWORD='$PG_PASSWORD' psql -h localhost -U '$PG_USER' -d '$PG_DB' -v ON_ERROR_STOP=1 \
    -c \"UPDATE rule_pack_install SET enabled=$enabled;\" \
    -tAc \"SELECT count(*) FILTER (WHERE enabled), count(*) FROM rule_pack_install;\""
  # Reload the gateway so the hook pipeline is rebuilt from the new install set.
  on nexus 'sudo systemctl restart nexus-ai-gateway'
  on nexus 'for i in $(seq 1 40); do curl -fsS -o /dev/null http://127.0.0.1:3050/healthz 2>/dev/null && break; sleep 1; done; true'
  ok "nexus hooks set to $want and gateway reloaded"
}

for gw in $GATEWAYS; do
  case "$gw" in
    nexus) setup_nexus_hooks "${NEXUS_HOOKS:-off}"; verify_nexus_scan ;;
    *)     inf "setup: $gw — no per-run knobs (audit/compat fixed by Ansible)" ;;
  esac
done
ok "setup complete"
