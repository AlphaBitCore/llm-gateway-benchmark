# LLM Gateway Benchmark Matrix — Architecture & Services

## Purpose
A reproducible, **multi-box** benchmark rig that runs every major LLM gateway
side-by-side against the **same shared mock upstream** — a fair N-way head-to-head
across implementation languages. Fully infrastructure-as-code, **spun up on demand
and torn down when idle** (not an always-on environment).

## Architecture
```
                    AWS account · 1 VPC · 1 public subnet (low-latency LAN)
   ┌───────────────────────────────────────────────────────────────────────┐
   │                                                                         │
   │   [ loadtest box (Go loadtest) ] ──drives──►  each gateway's public port │
   │                                                                         │
   │   ┌─────────┐ ┌─────────┐ ┌─────────┐ ┌──────┐ ┌─────────┐ ┌──────────┐ │
   │   │ Nexus   │ │ Bifrost │ │ LiteLLM │ │ Kong │ │ Portkey │ │TensorZero│ │
   │   │  (Go)   │ │  (Go)   │ │(Python) │ │(Lua) │ │ (Node)  │ │  (Rust)  │ │
   │   └────┬────┘ └────┬────┘ └────┬────┘ └──┬───┘ └────┬────┘ └────┬─────┘ │
   │        └───────────┴───────────┴─────────┴──────────┴───────────┘       │
   │                              all forward to ▼                           │
   │                       [ mock provider box  :3062 ]                      │
   │                  (shared OpenAI-compatible upstream, fixed latency)     │
   └───────────────────────────────────────────────────────────────────────┘
```
Each gateway is **isolated on its own dedicated box** (no cross-contention), all in
the **same subnet** for low, equal network latency to the shared mock.

## Services to be deployed (8 boxes, all host-native — no Docker)

| Box | Software | Language / Runtime | Port | Datastores (host-native) |
|---|---|---|---|---|
| **mock** | OpenAI-compatible mock provider | Go | 3062 | — |
| **nexus** | Nexus Gateway | Go | 3050 | PostgreSQL + Redis + NATS¹ |
| **bifrost** | Bifrost | Go | 8080 | PostgreSQL + Redis |
| **litellm** | LiteLLM proxy | Python | 4000 | PostgreSQL + Redis |
| **kong** | Kong AI Gateway (ai-proxy) | Lua / OpenResty | 8000 | PostgreSQL |
| **portkey** | Portkey Gateway | Node / TypeScript | 8787 | PostgreSQL + Redis |
| **tensorzero** | TensorZero Gateway | Rust | 3000 | — (ClickHouse-native, observability off) |
| **agentgateway** | agentgateway (llm mode, request-log DB) | Rust | 8090 | PostgreSQL |
| **loadtest** | Go loadtest (the only load generator) | Go | — | — |

¹ Nexus also runs NATS (its audit / event bus — architectural, not a cache).

## Standardization (so the comparison is fair)
- **All host-native installs** (no container overhead), each as a systemd service.
- **Same storage everywhere**: PostgreSQL for DB, Redis for cache. Nexus uses Redis
  too — semantic cache disabled, since we don't test that path.
- **Same OS, instance type, and kernel tuning** (sysctl, fd limits, CPU pinning) on
  every gateway box.
- **Same mock + same load stages** for all gateways; each gateway's exact config is
  published so results are reproducible and auditable.

## How it's managed (DevOps / IaC)
- **CloudFormation** provisions the infra (VPC, subnet, security group, the 8
  benchmark boxes plus an optional in-VPC control box (`DeployControl=true`), IAM).
- **Ansible** does the host-native install + tuning per role (idempotent, re-runnable).
- Anyone on the team can **deploy → run benchmarks → tear down** from the IaC;
  results reproduce.

## On-demand (cost-controlled)
This is a **throwaway, on-demand rig** — not always running:
- `cloudformation deploy` brings the whole matrix up (~minutes); `delete-stack`
  removes it entirely.
- Compute-optimized instances; **delete when idle** to avoid cost. Nothing is
  persistent except the IaC definitions in git.

---

### Repo layout
```
aws-cloudformation-perf-test/
├── ARCHITECTURE.md            ← this file
├── cloudformation/
│   └── perf-matrix-stack.yaml ← VPC + subnet + SG + 8 benchmark boxes (+ optional control box) + IAM
├── ansible/                   ← host-native install + tuning per role
│   ├── site.yml
│   ├── group_vars/
│   └── roles/{common,mock,nexus,bifrost,litellm,kong,portkey,tensorzero,agentgateway,loadtest}/
├── artifacts/                ← our bins + cp-ui + db-migrate built from source by build-box.sh (gitignored); agentgateway bin + vectorscan/libhs.a committed
└── scripts/                  ← deploy/orchestration helpers (gen-inventory.sh, box.sh, bench/)
```
