#!/usr/bin/env bash
# Register the mock as a provider + model + virtual key in Nexus via the admin API,
# then write the virtual key to a file for the load generator. Run on the nexus box
# after the control-plane (:3001) and ai-gateway (:3050) are up.
#
# Auth is the real OAuth2 + PKCE flow; we reuse the tested helper (cp_login /
# cp_token) which ships next to this script as the vendored nexus-auth.sh — no
# source-repo checkout needed. Everything created here is DATA (provider/model/VK)
# — no code or schema changes.
#
# Env:
#   AUTH_LIB     path to the OAuth helper (default: nexus-auth.sh beside this script)
#   CP_URL       control-plane base (default http://127.0.0.1:3001)
#   GW_URL       ai-gateway base    (default http://127.0.0.1:3050)
#   BASE_URL     mock base url (e.g. http://<mock-private-ip>:3062)        [required]
#   MODEL        model id clients send (default mock-gpt-4o)
#   ADMIN_EMAIL / ADMIN_PASSWORD   seeded admin (default admin@nexus.ai / nexus-demo)
#   VK_OUT       where to write the plaintext VK (default /etc/nexus/bench-vk)
set -euo pipefail

HELPER_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
AUTH_LIB="${AUTH_LIB:-$HELPER_DIR/nexus-auth.sh}"
CP_URL="${CP_URL:-http://127.0.0.1:3001}"
GW_URL="${GW_URL:-http://127.0.0.1:3050}"
BASE_URL="${BASE_URL:?mock BASE_URL required}"
MODEL="${MODEL:-mock-gpt-4o}"
VK_OUT="${VK_OUT:-/etc/nexus/bench-vk}"

# --- OAuth login via the repo's helper (admin@nexus.ai / nexus-demo from seed) ---
export NEXUS_TEST_TARGET="${NEXUS_TEST_TARGET:-bench}"
export NEXUS_CP_URL="$CP_URL"
export NEXUS_ADMIN_EMAIL="${ADMIN_EMAIL:-admin@nexus.ai}"
export NEXUS_ADMIN_PASSWORD="${ADMIN_PASSWORD:-nexus-demo}"
export NEXUS_OAUTH_CLIENT_ID="${NEXUS_OAUTH_CLIENT_ID:-cp-ui}"
# Headless admin login only: cp-ui's seeded redirect 127.0.0.1:3000/auth/callback is a
# valid registered redirect, so the PKCE flow validates. (Browser login goes through
# nginx HTTPS at the public IP — that https redirect is allow-listed by the nexus role.)
export NEXUS_OAUTH_REDIRECT_URI="${NEXUS_OAUTH_REDIRECT_URI:-http://127.0.0.1:3000/auth/callback}"
export NEXUS_TOKEN_CACHE="${NEXUS_TOKEN_CACHE:-/tmp/nexus_token_bench}"

# shellcheck source=/dev/null
. "$AUTH_LIB"
cp_login
TOKEN="$(cp_token)"
auth=(-H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json')

# --- 1) Provider -> mock (openai adapter composes {baseUrl}/v1/chat/completions) ---
prov_resp=$(curl -fsS "$CP_URL/api/admin/providers" "${auth[@]}" -X POST -d "$(jq -nc \
  --arg b "$BASE_URL" '{name:"mock-provider", displayName:"Mock Provider",
    adapterType:"openai", baseUrl:$b, enabled:true,
    credential:{name:"mock", apiKey:"mock-provider-credential"}}')" 2>/dev/null || true)
PROVIDER_ID=$(printf '%s' "$prov_resp" | jq -r '.id // .data.id // .provider.id // empty')
# Already exists (re-run) -> look it up by name. List/detail responses wrap in .data.
if [ -z "$PROVIDER_ID" ]; then
  PROVIDER_ID=$(curl -fsS "$CP_URL/api/admin/providers" "${auth[@]}" \
    | jq -r '(.data // .providers // .)[] | select(.name=="mock-provider") | .id' | head -1)
fi
[ -n "$PROVIDER_ID" ] || { echo "failed to create/find provider" >&2; exit 1; }

# --- 2) Model under the provider (by id), all features enabled ---
curl -fsS "$CP_URL/api/admin/providers/$PROVIDER_ID/models" "${auth[@]}" -X POST -d "$(jq -nc \
  --arg m "$MODEL" '{code:$m, providerModelId:$m, name:$m, type:"chat",
    inputPricePerMillion:1, outputPricePerMillion:1,
    maxContextTokens:12800, maxOutputTokens:4096, status:"active", enabled:true,
    features:["vision","function_calling","streaming","json_mode","thinking"]}')" \
  >/dev/null 2>&1 || echo "(model may already exist)"

# --- 3) Personal virtual key (active immediately; allowedModels [] = all) ---
vk_resp=$(curl -fsS "$CP_URL/api/my/virtual-keys" "${auth[@]}" -X POST -d \
  '{"name":"perf-mock-provider","enabled":true,"allowedModels":[]}')
VK=$(printf '%s' "$vk_resp" | jq -r '.key // .data.key // empty')
[ -n "$VK" ] || { echo "failed to create virtual key: $vk_resp" >&2; exit 1; }
install -d -m 0755 "$(dirname "$VK_OUT")"
printf '%s' "$VK" > "$VK_OUT"; chmod 0640 "$VK_OUT"

echo "nexus configured: provider=mock-provider id=$PROVIDER_ID model=$MODEL base=$BASE_URL"
echo "virtual key -> $VK_OUT"
