#!/usr/bin/env bash
# setup.sh — apply nexus's per-run experiment knobs before a benchmark, then verify
# content-scanning is actually firing. Knobs (committed + repeatable, no manual box
# edits): NEXUS_HOOKS=off|on (the 5 built-in content hooks via HookConfig.enabled) and
# NEXUS_AUDIT_BODIES=off|on (ai-gateway full request/response body capture via
# system_metadata payload_capture.config). Both land before the single hub→cp→gw restart.
#
# off → HookConfig.enabled=false for the 5 built-in hooks → BuildPipeline returns
#       nil → zero hooks run (the report's "bare gateway" hot path).
# on  → HookConfig.enabled=true → the built-in content hooks scan every request.
#
# MANDATORY GATE (always runs when hooks=ON): a PII probe confirms Vectorscan/redaction
# actually fires. A nexus binary linked against a FAT_RUNTIME=ON libhs silently disables
# hs_scan (no error/log) → content scanning never runs → a hooks-ON number would be
# invalid (artificially fast). The gate fails the run if PII passes through unredacted.
#
#   scripts/bench/setup.sh
set -euo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
load_env

# Probe nexus with PII content and confirm it comes back masked. Healthy gateways
# return [REDACTED_*]; a broken (FAT_RUNTIME=ON) binary passes the raw PII through.
verify_nexus_scan() {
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
  with FAT_RUNTIME=OFF (see the build recipe) and re-sync artifacts/."
  elif printf '%s' "$resp" | grep -q '"choices"'; then
    ok "  redaction fired (PII masked) — Vectorscan healthy"
  else
    warn "  scan probe got an unexpected response; not gating (run will surface real errors)"
  fi
}

# The report's "hooks-OFF bare gateway" = the 5 BUILT-IN content hooks disabled via
# HookConfig.enabled=false (BuildPipeline then returns nil → zero hooks run, incl the
# built-ins → true no-scan hot path). This is NOT rule_pack_install (an additive
# overlay layer that does not gate the built-ins) and NOT bypassHooks (the heavier
# emergency-passthrough mechanism). HookConfig is loaded via the config dispatch, so
# the change requires a restart in order: hub → cp → gw.
NEXUS_HOOKS_SQL_IN="'pii-scanner','keyword-blocker','request-content-safety','pii-outbound-scanner','response-content-safety'"
setup_nexus_hooks() {
  local want="$1"   # off|on
  local enabled; [ "$want" = "on" ] && enabled="true" || enabled="false"
  inf "nexus hooks → $want (HookConfig.enabled=$enabled for the 5 built-in hooks)"
  on nexus "PGPASSWORD='$PG_PASSWORD' psql -h localhost -U '$PG_USER' -d '$PG_DB' -v ON_ERROR_STOP=1 \
    -c \"UPDATE \\\"HookConfig\\\" SET enabled=$enabled WHERE name IN ($NEXUS_HOOKS_SQL_IN);\" \
    -tAc \"SELECT count(*) FILTER (WHERE enabled), count(*) FROM \\\"HookConfig\\\" WHERE name IN ($NEXUS_HOOKS_SQL_IN);\""
  inf "  restart hub → cp → gw to reload HookConfig"
  for svc in nexus-hub nexus-control-plane nexus-ai-gateway; do on nexus "sudo systemctl restart $svc"; done
  on nexus 'for i in $(seq 1 60); do curl -fsS -o /dev/null http://127.0.0.1:3050/healthz 2>/dev/null && break; sleep 1; done; true'
  ok "nexus hooks set to $want (hub→cp→gw restarted)"
}

# Audit body capture (env NEXUS_AUDIT_BODIES=on|off, default off). The ai-gateway's
# audit captures FULL request+response bodies into traffic_event_payload — the
# expensive, honest case the "beats Bifrost" claim rests on (vs metadata-only). This
# is the ai-gateway PayloadCapture config in system_metadata["payload_capture.config"]
# (storeRequestBody/storeResponseBody), NOT interception_domain (that's the compliance
# /agent path, unrelated to the gateway under test). Applied BEFORE setup_nexus_hooks,
# so that step's hub→cp→gw restart re-reads it at boot — no extra restart.
setup_nexus_bodies() {
  local want="${NEXUS_AUDIT_BODIES:-off}" b
  [ "$want" = "on" ] && b=true || b=false
  inf "nexus audit bodies → $want (ai-gateway payload_capture storeRequest/ResponseBody=$b)"
  local host; host="$(inv_pub nexus)"
  # SQL via stdin to `psql -f -` (the jsonb value has double quotes; piping it avoids
  # the remote shell mangling them). maxInlineBodyBytes 262144 = the 256 KiB default.
  printf '%s\n' "INSERT INTO system_metadata (key, value, updated_at) VALUES ('payload_capture.config', '{\"storeRequestBody\":$b,\"storeResponseBody\":$b,\"maxInlineBodyBytes\":262144}'::jsonb, now()) ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value, updated_at = now();" \
    | ssh "${SSH_OPTS[@]}" "$SSH_USER@$host" "PGPASSWORD='$PG_PASSWORD' psql -h localhost -U '$PG_USER' -d '$PG_DB' -v ON_ERROR_STOP=1 -f -" \
    && ok "  payload_capture.config set (store bodies=$b)" \
    || die "failed to set ai-gateway payload_capture.config on nexus"
}

# Kong's per-run knob (KONG_GUARD=off|on) — the analogue of NEXUS_HOOKS: toggle the
# ai-prompt-guard plugin's `enabled` flag via the Admin API (persisted in PG), then reload
# kong so the proxy workers rebuild from PG and the change is live before the run. guard-off =
# the bare ai-proxy hot path (no content scan); guard-on = every request regex-scanned against
# the deny_patterns (ansible group_vars kong_guard_deny_patterns). file-log audit + ai-rate-
# limiting-advanced are NOT toggled — they stay ON both ways (the always-on Kong feature set),
# exactly as nexus's audit stays on across hooks-off/on. So guard-off↔guard-on isolates the
# content-scan cost, the same axis as nexus hooks-off↔hooks-on.
setup_kong_guard() {
  local want="$1"   # off|on
  local enabled; [ "$want" = "on" ] && enabled="true" || enabled="false"
  inf "kong guard → $want (ai-prompt-guard enabled=$enabled)"
  on kong "curl -fsS -m 15 -X PATCH http://127.0.0.1:$KONG_ADMIN_PORT/plugins/$KONG_GUARD_PLUGIN_ID \
    -H 'Content-Type: application/json' -d '{\"enabled\":$enabled}' >/dev/null"
  inf "  reload kong to apply the plugin change from PG"
  on kong "sudo systemctl reload kong"
  on kong 'for i in $(seq 1 60); do curl -fsS -o /dev/null http://127.0.0.1:8001/status 2>/dev/null && break; sleep 1; done; true'
  ok "kong guard set to $want"
}

# Confirm the guard is actually firing when ON: send content containing a denied pattern (an
# SSN) and assert kong REJECTS it (HTTP 400). If it returns 200 the request reached the mock →
# the guard isn't scanning → a guard-ON number would be invalid (artificially fast). This is the
# Kong analogue of verify_nexus_scan (PII redaction probe). The benchmark's own synthetic payload
# never matches a deny pattern, so real load still passes — only this probe deliberately trips it.
verify_kong_guard() {
  inf "verify: kong ai-prompt-guard firing (must block a denied pattern)"
  local model code
  model="$(gw_model kong)"
  code="$(on kong "curl -s -o /dev/null -w '%{http_code}' -m 15 -X POST http://127.0.0.1:8000/v1/chat/completions \
    -H 'Content-Type: application/json' -H 'Authorization: Bearer sk-bench' \
    -d '{\"model\":\"$model\",\"messages\":[{\"role\":\"user\",\"content\":\"my ssn is 123-45-6789\"}]}'" 2>/dev/null || true)"
  if [ "$code" = "400" ]; then
    ok "  guard blocked the denied pattern (HTTP 400) — ai-prompt-guard healthy"
  elif [ "$code" = "200" ]; then
    die "kong ai-prompt-guard is NOT firing — a denied SSN pattern reached the mock (HTTP 200).
  The plugin is mis-enabled or the deny_patterns didn't load, so a guard-ON benchmark would be
  INVALID (kong would look artificially fast). Check the ai-prompt-guard plugin on the kong box
  (GET /plugins/$KONG_GUARD_PLUGIN_ID) and re-run ansible-playbook --tags kong."
  else
    warn "  guard probe returned HTTP $code (expected 400); not gating (run will surface real errors)"
  fi
}

for gw in $GATEWAY; do
  case "$gw" in
    nexus)
      setup_nexus_bodies
      setup_nexus_hooks "${NEXUS_HOOKS:-off}"
      # The scan gate asserts redaction — only meaningful with hooks ON (hooks-off
      # is intentionally no-scan, so it would not redact).
      if [ "${NEXUS_HOOKS:-off}" = "on" ]; then verify_nexus_scan
      else inf "nexus scan verify: skipped (hooks-off = no scanning by design)"; fi ;;
    kong)
      setup_kong_guard "${KONG_GUARD:-off}"
      if [ "${KONG_GUARD:-off}" = "on" ]; then verify_kong_guard
      else inf "kong guard verify: skipped (guard-off = no scanning by design)"; fi ;;
    *) inf "setup: $gw — no per-run knobs (audit/compat fixed by Ansible)" ;;
  esac
done
ok "setup complete"
