# Audit-Endurance — run plan & scope (methodology note)

Companion to the spec (`audit-endurance-spec-v2.md`). Records the load parameters, the published
field, and one **deliberate deviation** from spec v2 §4.5 so it is documented, not silent.

## Load (spec v2 — unchanged)

- **Tier: 550 input / 150 output tokens** (LLMPerf realistic-chat), profile `nonstream-550`. Same
  tier for Phase A and Phase B.
- **Phase A** (open-loop governed ceiling): steps 2k / 4k / 8k / 16k / 24k req/s (LiteLLM
  250 / 500 / 1k / 2k), 5 min/step. Pass = RSS slope ≈ 0 over final 3 min + p99 < 2s + persisted == completed.
- **Phase B** (endurance soak): 5,000 req/s, 30 min, backend down 30s at minute 15. LiteLLM at 80%
  of its measured Phase A ceiling. n=2 (>10% Lost disagreement → third round).

## Published field = spec v2's 5 rows

The headline Audit-Endurance table runs exactly these:

| Row | Gateway | Load |
|---|---|---|
| Nexus (scanning off) | nexus, NEXUS_HOOKS=off | 5k |
| Nexus (scanning on)  | nexus, NEXUS_HOOKS=on  | 5k |
| agentgateway         | agentgateway           | 5k |
| Bifrost              | bifrost                | 5k |
| LiteLLM              | litellm                | 0.8 × its Phase A ceiling |

## Deviation from spec v2 §4.5 (deliberate, disclosed)

The rig now **provisions** dedicated datastore boxes for **Kong** (PostgreSQL, `kong-db`) and
**TensorZero** (ClickHouse, `tensorzero-db`), and **Portkey** is deployable. This is a **superset**
of spec v2, which excluded these three. They are wired and measurable through the same harness
(`lib.sh` store dispatch), **but are NOT part of the published 5-row field** — they stay characterized
in v1.0 and are available for the standing vendor re-run offer / ad-hoc runs. Wired for topology
consistency (every stateful gateway on its own datastore box) and future readiness. The §4.5 exclusion
rationale still holds for the headline:

- **Kong** — file-log is metadata-only (no payload parity); its PG is the *config* store, not audit.
- **TensorZero** — ClickHouse breaks the identical-DB parity design (disclosed asymmetry).
- **Portkey** — the OSS build persists nothing.

## Per-gateway store / reconcile / fault (`lib.sh` `store_*`)

| gateway | store kind | reconcile | minute-15 fault |
|---|---|---|---|
| nexus / bifrost / litellm / agentgateway | PostgreSQL on `<gw>-db` | row/id count via psql | stop `postgresql` 30s |
| kong (out-of-headline) | file-log on the kong box (PG = config) | `wc -l` of `audit.log*` | rotate the log 30s |
| tensorzero (out-of-headline) | ClickHouse on `tensorzero-db` | row count via `clickhouse-client` | stop `clickhouse-server` 30s |
| portkey (out-of-headline) | none (OSS stateless) | N/A (records expected N/A, persisted 0) | none |

## Running it

**build-box auth (keyless, like the rest of the rig):** the builder authorizes YOUR ssh pubkey
(`~/.ssh/id_ed25519` etc., same key control-ssh-setup uses) via user-data, so it needs **no rig
`.pem`** — it connects with your own key. For a **private** `NEXUS_REPO` (git@…), `ssh-add` that key
first so `-A` forwards it to the builder for the clone; on the control box run from a session where
your GitHub-authorized key is loaded. `KEY_NAME`/`.pem` are only a fallback if you have no ssh key.

```bash
# per campaign: build from source first (fills artifacts/) — keyless; add a private-repo override if needed
scripts/build-box.sh
# private nexus source (internal testing):
#   ssh-add ~/.ssh/id_ed25519
#   NEXUS_REPO=git@github.com:itechchoice/abc-nexus-gateway.git scripts/build-box.sh

# bring up shared infra, then each headline gateway (its DB box comes with it)
./deploy.sh
scripts/gateway.sh up nexus    # then agentgateway, bifrost, litellm as needed
scripts/gen-inventory.sh <stack> <key.pem> <region>   # writes the resolved vpc_cidr
cd ansible && ansible-playbook -i inventory.ini site.yml

# Phase A (ceiling) then Phase B (soak) per row:
GW=nexus NEXUS_HOOKS=off scripts/bench/phase-a-ceiling.sh
ROW_LABEL=nexus-scanoff GW=nexus NEXUS_HOOKS=off scripts/bench/phase-b-soak.sh
# … agentgateway, bifrost; litellm: phase-a first, then LITELLM_CEILING=<measured> phase-b
scripts/bench/phase-b-soak.sh --table          # the 5-row headline
```
