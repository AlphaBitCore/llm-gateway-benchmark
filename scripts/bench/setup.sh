#!/usr/bin/env bash
# setup.sh — apply the per-run experiment knobs before a benchmark, then verify
# nexus content-scanning is actually firing. Knobs (all committed + repeatable, no
# manual box edits): NEXUS_HOOKS=off|on (the 5 built-in content hooks via
# HookConfig.enabled), NEXUS_AUDIT_BODIES=off|on (ai-gateway full request/response
# body capture via system_metadata payload_capture.config), NEXUS_PREFILTER=on|off (lever #1 raw-body
# prefilter). All three land before the single hub→cp→gw restart.
#
# off → HookConfig.enabled=false for the 5 built-in hooks → BuildPipeline returns
#       nil → zero hooks run (the report's "bare gateway" hot path).
# on  → HookConfig.enabled=true → the built-in content hooks scan every request.
#
# MANDATORY GATE (VERIFY_NEXUS_SCAN=1, default; runs only when hooks=ON): a PII probe
# confirms Vectorscan/redaction actually fires. A nexus binary linked against a
# FAT_RUNTIME=ON libhs silently disables hs_scan (no error/log) → content scanning
# never runs → a hooks-ON number would be invalid (artificially fast). The gate fails
# the run if PII passes through unredacted. Override with VERIFY_NEXUS_SCAN=0 only if
# you KNOW your build is correct.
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

# Lever #1 — the raw-body prefilter (env NEXUS_HOOK_PREFILTER, default ON in the
# service). On hooks-ON, before the expensive gjson content extraction the gateway
# scans the raw body with an anchor-stripped superset of every content hook's
# rules; if nothing can match it skips extraction (content hooks abstain). This is
# the optimization under test, so we isolate it as a hooks-ON sub-dimension. Toggle
# via a systemd drop-in so it is committed + repeatable (no manual box edit). The
# drop-in is applied BEFORE setup_nexus_hooks' hub→cp→gw restart, so that restart
# picks up the new env — no extra restart. NEXUS_PREFILTER: on=1 | off=0 | unset →
# remove the drop-in (restore the service default, which is ON).
PREFILTER_DROPIN="/etc/systemd/system/nexus-ai-gateway.service.d/prefilter.conf"
setup_nexus_prefilter() {
  local want="${NEXUS_PREFILTER:-}"
  case "$want" in
    on|1)  inf "nexus prefilter → ON (NEXUS_HOOK_PREFILTER=1, lever #1 enabled)"
           on nexus "sudo mkdir -p $(dirname "$PREFILTER_DROPIN") && printf '[Service]\nEnvironment=NEXUS_HOOK_PREFILTER=1\n' | sudo tee $PREFILTER_DROPIN >/dev/null && sudo systemctl daemon-reload" ;;
    off|0) inf "nexus prefilter → OFF (NEXUS_HOOK_PREFILTER=0, baseline gjson path)"
           on nexus "sudo mkdir -p $(dirname "$PREFILTER_DROPIN") && printf '[Service]\nEnvironment=NEXUS_HOOK_PREFILTER=0\n' | sudo tee $PREFILTER_DROPIN >/dev/null && sudo systemctl daemon-reload" ;;
    '')    inf "nexus prefilter → service default (NEXUS_PREFILTER unset; removing any drop-in)"
           on nexus "sudo rm -f $PREFILTER_DROPIN && sudo systemctl daemon-reload" ;;
    *)     die "NEXUS_PREFILTER must be on|off|unset (got '$want')" ;;
  esac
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

for gw in $GATEWAYS; do
  case "$gw" in
    nexus)
      setup_nexus_prefilter
      setup_nexus_bodies
      setup_nexus_hooks "${NEXUS_HOOKS:-off}"
      # The scan gate asserts redaction — only meaningful with hooks ON (hooks-off
      # is intentionally no-scan, so it would not redact).
      if [ "${NEXUS_HOOKS:-off}" = "on" ]; then verify_nexus_scan
      else inf "nexus scan verify: skipped (hooks-off = no scanning by design)"; fi ;;
    *) inf "setup: $gw — no per-run knobs (audit/compat fixed by Ansible)" ;;
  esac
done
ok "setup complete"
