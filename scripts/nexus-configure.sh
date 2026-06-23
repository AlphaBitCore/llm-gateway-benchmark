#!/bin/bash
# Register the mock as a provider + model + virtual key in Nexus via the admin API.
# Mirrors ~/Downloads/nexus-mock-provider/CONFIGURE-NEXUS.md (data, not code).
# Run on the nexus box after the control-plane API (:3001) is up.
#
# Env: BASE_URL (mock base url, e.g. http://<mock-private-ip>:3062), MODEL (mock-gpt-4o)
set -euo pipefail

CP="${CP_API:-http://127.0.0.1:3001}"
BASE_URL="${BASE_URL:?mock BASE_URL required}"
MODEL="${MODEL:-mock-gpt-4o}"

# 1) Admin token. The repo's prod-login/cp_login helper is authoritative; this
#    falls back to the seeded admin credentials. Confirm on first deploy.
TOKEN="${ADMIN_TOKEN:-}"
if [ -z "$TOKEN" ]; then
  TOKEN=$(curl -fsS "$CP/api/auth/login" -H 'Content-Type: application/json' \
    -d "{\"email\":\"${ADMIN_EMAIL:-admin@nexus.local}\",\"password\":\"${ADMIN_PASSWORD:-admin}\"}" \
    | jq -r '.token // .accessToken // empty')
fi
AUTH=(-H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json')

# 2) Provider → mock (OpenAI adapter; base_url composes {base}/v1/chat/completions)
curl -fsS "$CP/api/admin/providers" "${AUTH[@]}" -X POST -d "{
  \"name\": \"mock-provider\", \"adapterType\": \"openai\",
  \"baseUrl\": \"$BASE_URL\", \"apiKey\": \"mock-provider-credential\"
}" || echo "(provider may already exist)"

# 3) Model under the provider (manual; Nexus does not auto-discover)
curl -fsS "$CP/api/admin/models" "${AUTH[@]}" -X POST -d "{
  \"providerName\": \"mock-provider\", \"modelId\": \"$MODEL\", \"type\": \"chat\",
  \"maxContextTokens\": 12800, \"maxOutputTokens\": 4096
}" || echo "(model may already exist)"

# 4) Virtual key for the loadtest
curl -fsS "$CP/api/admin/virtual-keys" "${AUTH[@]}" -X POST -d "{
  \"name\": \"bench-vk\", \"models\": [\"$MODEL\"]
}" || echo "(vk may already exist)"

echo "nexus configured: provider mock-provider -> $BASE_URL, model $MODEL"
echo "NOTE: exact admin paths/auth are per-repo — confirm against CONFIGURE-NEXUS.md on first deploy."
