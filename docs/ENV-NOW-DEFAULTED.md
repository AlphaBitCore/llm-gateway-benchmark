# Perf env vars that are now CODE DEFAULTS (drop them from the deploy env)

The Nexus gateway now ships the rig's optimal values as **code defaults**, so a stock
deploy needs zero perf env. The variables in **Section A** can be **removed entirely**
from this repo's env scripts (e.g. `deploy.env*`, the ansible env template) — not
setting them yields the optimal value. Each row gives the default, the source file in
`itech-nexus-gateway`, and the value to set if you ever want to revert.

**Section B** lists the one variable that must STILL be set explicitly on the bare-EC2
rig.

---

## A. Remove from the deploy env (code default == optimal)

| Env var | Code default | Revert value | Source (itech-nexus-gateway) |
|---|---|---|---|
| `NEXUS_AUDIT_WIRE` | `binary` (gw→hub binary TLV; Hub dual-reads) | `json` | `packages/ai-gateway/internal/platform/audit/writer.go` |
| `AI_GATEWAY_AUDIT_CODEC` | `s2` | `zstd` | `packages/shared/audit/compress.go` |
| `AI_GATEWAY_AUDIT_LOSS_MODE` | `spillblock` (zero-loss: durable disk spool off the request path, then bounded back-pressure only if the spool itself saturates — spill's throughput with no drop window) | `block` (hard back-pressure) / `spill` / `drop` (lossy opt-outs; empty/unknown → `block`) | `packages/ai-gateway/internal/config` (default) + `…/internal/platform/audit` |
| `NEXUS_QUOTA_WRITE_BEHIND` | **on** | `0` (strict synchronous per-request) | `packages/ai-gateway/cmd/ai-gateway/wiring/quota.go` |
| `NEXUS_CREDSTATS_WRITE_BEHIND` | **on** | `0` | `packages/ai-gateway/cmd/ai-gateway/wiring/boot.go` |
| `NEXUS_EVENTS_MAX_BYTES` | `auto` = **15% of total RAM** (logs a WARN at boot with the chosen value) | fixed size e.g. `32GB` | `packages/shared/transport/mq/streams.go` |
| `NEXUS_EVENTS_STORAGE` | `memory` (in-RAM stream; frees the data disk) | `file` (durable across broker restart) | `packages/shared/transport/mq/streams.go` |
| `NEXUS_CGO_SCAN_LIMIT` | `auto` ≈ `GOMAXPROCS-2` (floor 2) | integer / `0` = off | `packages/shared/policy/hooks/matcher/vectorscan.go` |
| `NEXUS_LAZY_CANONICAL` | **on** | `0` | `packages/ai-gateway/internal/ingress/proxy/proxy.go` |
| `NEXUS_HUB_AUDIT_DRAIN_DUTY_CYCLE` | `0.3` (fixed duty cycle) | `0` = adaptive, `>=1` = off | `packages/nexus-hub/internal/config/config.go` |
| `AI_GATEWAY_AUDIT_MAX_QUEUED_RECORDS` | `10000` | integer | `packages/ai-gateway/internal/platform/audit/audit.go` |
| `AI_GATEWAY_REQUEST_READ_BUF_KB` | `64` | integer | `packages/ai-gateway/internal/config/config.go` |

Upstream HTTP connection pool (also code/yaml defaults now; env keys are override-only —
remove them too):

| Setting | Code default | Override env key |
|---|---|---|
| `MaxConnsPerHost` | `5000` | `AI_GATEWAY_UPSTREAM_MAX_CONNS_PER_HOST` |
| `MaxIdleConnsPerHost` | `500` | `AI_GATEWAY_UPSTREAM_MAX_IDLE_CONNS_PER_HOST` |
| `MaxIdleConns` | `2000` | `AI_GATEWAY_UPSTREAM_MAX_IDLE_CONNS` |

---

## B. Keep setting this one explicitly on the rig

- **`GOMEMLIMIT`** — the gateway now **auto-sets it from the cgroup memory limit (~70%)
  when unset**, logging a WARN. But a **bare EC2 host usually has no cgroup memory
  limit**, so the auto-detect finds nothing and leaves the heap with no soft cap. So the
  rig's per-service `GOMEMLIMIT` MUST still be set explicitly (≈ 70% of the box RAM,
  e.g. `GOMEMLIMIT=22GiB` on a 32 GiB box). Container / K8s deployments get the
  auto-set; bare EC2 does not.

---

## TL;DR for the script edit

Delete every Section-A variable from the deploy env (code defaults are already optimal,
customers get zero-config). Keep only `GOMEMLIMIT` set explicitly, because bare EC2 has
no cgroup limit for the auto-set to read.
