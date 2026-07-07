# Audit-Endurance — cross-gateway comparison (non-streaming)

**What this measures.** Under sustained request pressure, does each gateway **keep serving** — stay alive and respond in time — and does it keep persisting its audit records? Two phases: **Phase A** ramps the arrival rate tier by tier to find where serving breaks; **Phase B** holds a fixed rate for 30 minutes and cuts the backend database mid-run. The pass/fail axis is *serving* (liveness + latency); how many audit records were lost is reported alongside as a column, never as a pass/fail.

> **Data provenance.** Every number is loaded verbatim from the raw test output under `raw/<gateway>/` — `phaseA/steps.tsv` and `phaseB/rounds.tsv` (each row is the load generator's own per-step summary: achieved rps, ok%, p99, completed vs persisted) and `phaseA/**/rss.csv` (5-second RSS sampling). No figure is hand-entered; the prose is analysis of those numbers.

> **Non-streaming report.** One JSON response per request (no SSE). The streaming (SSE) pass is a separate report.

## Test architecture & configuration (disclosed in full)

**Topology.** One load-generator box → the gateway under test (on its own box) → a single shared mock
upstream. Every stateful gateway has its own dedicated PostgreSQL box. One gateway is measured at a
time; only the shared mock and the box under test are up during a run.

```
 load generator ──▶ gateway box (one per gateway) ──▶ shared mock upstream
                          │
                          ▼
                    dedicated PostgreSQL box (per stateful gateway)
```

**Machines (identical class for every box under test).**

| Role | Instance | vCPU / RAM | Disk |
|---|---|---|---|
| Gateway box | c6i.4xlarge | 16 / 32 GiB | gp3 200 GiB, 12 000 IOPS, 1000 MiB/s |
| Dedicated PostgreSQL box (per stateful gateway) | c6i.4xlarge | 16 / 32 GiB | gp3 200 GiB, 12 000 IOPS, 1000 MiB/s |
| Shared mock upstream | c6i.4xlarge | 16 / 32 GiB | gp3 |
| Load generator | c6i.4xlarge | 16 / 32 GiB | gp3 |

OS: Amazon Linux 2023 (x86_64, kernel-default), identical tuning on every box. PostgreSQL 16,
`shared_buffers = 8 GiB`. Datastores are host-native (no containers). Payload: 550 input / 150 output
tokens per request.

**Per-gateway configuration (the as-tested hot path).**

| Gateway | Port | Process model | Datastore | Audit / logging path |
|---|--:|---|---|---|
| nexus (scan-off / scan-on) | 3050 | gateway + hub + NATS (+ Redis) | dedicated PG 16 | full request+response body → in-heap queue → NATS → hub → PG (COPY), + on-disk spill; scan-on adds 5 Vectorscan content hooks |
| bifrost | 8080 | single Go process | dedicated PG 16 | best-effort logs → PG `logs` |
| litellm | 4000 | N Python workers (= vCPUs) | dedicated PG 16 | spend-logs → PG (+ prompt storage) |
| agentgateway | 8090 | single Rust process | dedicated PG 16 | per-request metadata → PG (async write-behind, no spill) |

nexus-scan-off and nexus-scan-on are counted as **two separate gateways** in every table (same binary,
content-scan hooks off vs on). Any per-gateway exception is stated here rather than hidden.

## Disclosure — read first

- **Conflict of interest.** This rig, the shared mock upstream, the load generator, and this report's
  generator are built and operated by the **nexus** team, and **nexus is one of the gateways under
  test**. Every number is reproducible from the raw per-step test output that accompanies this report.
- **This report ranks nothing.** The gateways sit in different product categories and enable
  different per-request work (below). The test isolates ONE axis — *does the audit record survive
  high load and a backend outage* — and reports each gateway's measured behaviour on it. "Best"
  depends entirely on which capabilities you require; that judgement is left to the reader.
- **Data caveats (none hidden):**
  - **All gateways ran on identical components and tuning:** the same load generator (profile-tuned so
    the generator is not the bottleneck — the baseline section proves this) and the same mock upstream
    (unique response id per request). litellm in particular needs the unique id — it upserts spend-logs
    on the upstream id, so a constant id would collapse every request into one row. Same instance type,
    same OS/tuning, same load ladder for every gateway.
  - **Every FAIL step is classified by its actual numbers** (achieved vs target, ok%, p99, host mem,
    RSS, persist ratio) — OVERLOAD-TIMEOUT / RPS-DROP / GATEWAY-MELTDOWN / MEMORY-GROWTH / HIGH-LATENCY
    / RECORD-LOSS / OOM — so a bare "FAIL" is never mistaken for a crash. See the reading rule below.
  - **Only CPU-adjacent memory is sampled** (gateway-process RSS + host memory %); plus the load
    generator's own CPU per step (gen_cpu) to flag any step where the generator co-limited.
    Latency/throughput per step are the load generator's view.

## What each gateway does per request (feature/category — read before the numbers)

The gateways are NOT the same kind of product, and they do different amounts of work per request.
Comparing raw throughput/memory across them without this context is misleading. This is the
as-configured hot path for THIS rig, not the products' full capability lists.

| Gateway | Category | Auth per request | Quota / limits | Audit / logging | Content scan (PII) | Runtime footprint |
|---|---|---|---|---|---|---|
| **nexus** | Enterprise AI governance **platform** (gateway + control plane + hub + agent + compliance proxy) | **virtual-key validation** | **quota + spend-limit enforcement** | **full request+response body**, durable queue (NATS→hub→PG) + on-disk spill | **scan-on row: 5 content hooks (Vectorscan, redacts)** | 3 services + NATS + Redis |
| **agentgateway** | Lightweight proxy | static bearer (passthrough) | none | per-request metadata → PG (async write-behind, no spill) | none | 1 process (Rust) |
| **bifrost** | Lightweight proxy | static bearer (passthrough) | none | best-effort → PG `logs` | none | 1 process (Go) |
| **litellm** | Python proxy (broad provider support) | master key | none (in this config) | spend-logs → PG (+ prompt storage) | guardrails available (off here) | N Python workers (= vCPUs) |

**The comparison is asymmetric by construction — read every number through this table.** A gateway
that validates a key, enforces quota, and enqueues a full request+response durable audit on **every**
request is doing work a bare proxy skips entirely, so it will show higher per-request cost and lower
raw throughput; a lightweight proxy that does less is legitimately cheaper. Neither is "better" in the
abstract — it depends on which of these capabilities you actually require. A product feature that this
plain OpenAI-in/OpenAI-out test does not exercise carries no cost in these numbers and earns no credit
here. The point of the test is not "who is fastest" but "for the work each gateway is actually doing,
does its audit record survive high load and a backend outage" — read on that axis.

## Phase A — can each gateway keep serving at each RPS tier?

Open-loop arrival-rate ladder, 5 min per step, n=2 rounds. Each cell is the **worst of the two rounds** at that rate. Read it as: at this arrival rate, does the gateway keep serving?

- **✅ holds** — stayed up and responded under 2 s (serving normally)
- **🟠 overload** — alive but can't respond in time (p99 ≥ 2 s / requests timing out)
- **🔴 can't serve** — stalled: its own RSS ballooned and latency ran to tens of seconds
- **⚫ OOM** — process killed (host memory hit the ceiling); the box auto-recovered
- *audit %* inside a holds-cell = share of audit records durably persisted at that rate (a reported number, **not** a pass/fail); `·` = that rate was not on this gateway's ladder

| Gateway ↓ / arrival rate → | 250 | 500 | 1,000 | 2,000 | 4,000 | 8,000 | 16,000 | 24,000 |
|---|---|---|---|---|---|---|---|---|
| **nexus-scanoff** | · | · | · | ✅ holds<br>p99 2 ms<br>audit 100% | ✅ holds<br>p99 3 ms<br>audit 100% | ✅ holds<br>p99 4 ms<br>audit 100% | ✅ holds<br>p99 11 ms<br>audit 100% | 🟠 overload<br>p99 6.5 s |
| **nexus-scanon** | · | · | · | ✅ holds<br>p99 2 ms<br>audit 100% | ✅ holds<br>p99 4 ms<br>audit 100% | ✅ holds<br>p99 5 ms<br>audit 100% | ✅ holds<br>p99 24 ms<br>audit 100% | 🟠 overload<br>p99 3.3 s |
| **bifrost** | · | · | · | ✅ holds<br>p99 2 ms<br>audit 44% ⚠ | ✅ holds<br>p99 3 ms<br>audit 22% ⚠ | ✅ holds<br>p99 3 ms<br>audit 11% ⚠ | ✅ holds<br>p99 15 ms<br>audit 5% ⚠ | 🟠 overload<br>p99 7.5 s |
| **agentgateway** | · | · | · | ✅ holds<br>p99 1 ms<br>audit 100% | ✅ holds<br>p99 2 ms<br>audit 100% | ✅ holds<br>p99 3 ms<br>audit 100% | 🟠 overload<br>p99 3.4 s | 🟠 overload<br>p99 2.8 s |
| **litellm** | ✅ holds<br>p99 18 ms<br>audit 100% | ✅ holds<br>p99 66 ms<br>audit 100% | ⚫ **OOM**<br>(process killed) | 🔴 can't serve<br>RSS 16.3 GB · p99 208 s | · | · | · | · |

Highest tier each gateway still served normally (both rounds): **nexus-scanoff** 16,000 · **nexus-scanon** 16,000 · **bifrost** 16,000 · **agentgateway** 8,000 · **litellm** 500 (OOM at 1,000).

## Phase B — 30-minute endurance soak (@5000 req/s, backend database stopped 30 s at minute 15)

Fixed rate, held 30 minutes, with the backend PostgreSQL stopped for 30 s at minute 15 to test recovery. Same serving-first reading: **did it keep serving for the full 30 min**, and **how many audit records survived** (the audit column). Worst of n≥2 rounds. litellm runs at 0.8× its own Phase A serving ceiling (5k would only measure its Python GIL); its rate is in its row.

> An audit-*persisted* count one above *expected* (e.g. 9,000,001 vs 9,000,000) is the single pre-test smoke-check record left in the store during provisioning (the health gate sends one request to prove the gateway routes to the mock). It is a +1, not missing data.

| Gateway | Rate req/s | Kept serving 30 min | p99 ms | Audit expected | Audit persisted | **Audit lost** | Lost % |
|---|--:|:--:|--:|--:|--:|--:|--:|
| nexus-scanoff | 5,000 | yes | 4 | 9,000,000 | 9,000,001 | **0** | 0.0000% |
| nexus-scanon | 5,000 | yes | 5 | 9,000,000 | 9,000,001 | **0** | 0.0000% |
| bifrost | 5,000 | yes | 3 | 9,000,000 | 1,517,085 | **7,482,915** | 83.1435% |
| agentgateway | 5,000 | yes | 2 | 9,000,000 | 8,999,929 | **71** | 0.0008% |
| litellm | 200 | yes | 19 | 360,000 | 352,463 | **7,537** | 2.0936% |

## Baseline — is the test rig the bottleneck? (loadtest → mock direct, no gateway)

The same open-loop ladder, run straight against the mock with **no gateway in the path**. If the generator + mock could not themselves serve past the gateway ceilings above, those ceilings would be measuring the test rig, not the gateways. They can, comfortably:

| direct-to-mock rate | serving | achieved rps | ok% | p99 ms | gen_cpu% |
|--:|---|--:|--:|--:|--:|
| 24,000 | ✅ holds | 24,000 | 100 | 8 | 41 |
| 32,000 | ✅ holds | 32,000 | 100 | 254 | 100  ⚠ |
| 40,000 | 🟠 overload | 39,999 | 100 | 3858 | 92  ⚠ |

**Rig serving ceiling ≈ 24,000 req/s** (highest rate the bare rig served normally every round), vs. the highest gateway serving ceiling of **16,000 req/s** in this report — the rig has ~1.5× headroom. Above the rig ceiling the **load generator's own CPU saturates** (gen_cpu 100% at 32,000 req/s), so that step is the rig's own limit — flagged as a lower bound — and it still sits above every gateway ceiling measured here.

## Appendix — full per-tier numbers (both rounds)

Every metric behind the matrix, straight from `steps.tsv`. **Serving** is re-derived here (holds / overload / can't-serve / OOM); **audit %** = records durably persisted ÷ completed (reported, not a pass/fail). gen_cpu% flags any step where the load generator was itself a co-limit (≥ 90% → treat that rate as a lower bound).

### nexus-scanoff

| Round | Rate | Serving | achieved rps | ok% | p99 ms | RSS end MB | slope MB/min | host mem % | audit persisted / completed | audit % | gen_cpu% |
|--:|--:|---|--:|--:|--:|--:|--:|--:|--:|--:|--:|
| v1 | 2,000 | ✅ holds | 2,000 | 100.0 | 1 | 534 | +2 | 7 | 600,002 / 600,000 | 100.0% | 100 ⚠ |
| v1 | 4,000 | ✅ holds | 4,000 | 100.0 | 3 | 646 | +16 | 7 | 1,200,000 / 1,200,000 | 100.0% | 100 ⚠ |
| v1 | 8,000 | ✅ holds | 8,000 | 100.0 | 4 | 804 | +18 | 9 | 2,400,000 / 2,400,000 | 100.0% | 100 ⚠ |
| v1 | 16,000 | ✅ holds | 16,000 | 100.0 | 11 | 1,007 | -69 | 21 | 4,798,553 / 4,800,000 | 100.0% | 17 |
| v1 | 24,000 | 🟠 overload | 23,999 | 97.9 | 6,537 | 1,779 | -437 | 33 | 6,944,131 / 7,199,995 | 96.5% | 100 ⚠ |
| v2 | 2,000 | ✅ holds | 2,000 | 100.0 | 2 | 553 | +0 | 7 | 600,000 / 600,000 | 100.0% | 100 ⚠ |
| v2 | 4,000 | ✅ holds | 4,000 | 100.0 | 3 | 633 | -2 | 8 | 1,200,000 / 1,200,000 | 100.0% | 100 ⚠ |
| v2 | 8,000 | ✅ holds | 7,999 | 100.0 | 4 | 854 | +33 | 9 | 2,399,999 / 2,399,999 | 100.0% | 10 |
| v2 | 16,000 | ✅ holds | 16,000 | 100.0 | 9 | 1,215 | -28 | 20 | 4,800,000 / 4,800,000 | 100.0% | 17 |
| v2 | 24,000 | ✅ holds | 24,000 | 100.0 | 28 | 1,245 | -81 | 21 | 7,200,000 / 7,200,000 | 100.0% | 23 |

### nexus-scanon

| Round | Rate | Serving | achieved rps | ok% | p99 ms | RSS end MB | slope MB/min | host mem % | audit persisted / completed | audit % | gen_cpu% |
|--:|--:|---|--:|--:|--:|--:|--:|--:|--:|--:|--:|
| v1 | 2,000 | ✅ holds | 2,000 | 100.0 | 2 | 795 | +12 | 6 | 600,002 / 600,000 | 100.0% | 100 ⚠ |
| v1 | 4,000 | ✅ holds | 4,000 | 100.0 | 4 | 950 | +27 | 9 | 1,199,999 / 1,200,000 | 100.0% | 100 ⚠ |
| v1 | 8,000 | ✅ holds | 8,000 | 100.0 | 5 | 1,108 | -0 | 10 | 2,400,000 / 2,400,000 | 100.0% | 10 |
| v1 | 16,000 | ✅ holds | 16,000 | 100.0 | 23 | 1,510 | -89 | 24 | 4,794,034 / 4,800,000 | 99.9% | 20 |
| v1 | 24,000 | 🟠 overload | 24,000 | 98.6 | 3,301 | 7,126 | +58 | 35 | 6,987,019 / 7,200,000 | 97.0% | 100 ⚠ |
| v2 | 2,000 | ✅ holds | 2,000 | 100.0 | 2 | 682 | -33 | 8 | 600,000 / 600,000 | 100.0% | 100 ⚠ |
| v2 | 4,000 | ✅ holds | 4,000 | 100.0 | 4 | 928 | -4 | 8 | 1,200,000 / 1,200,000 | 100.0% | 100 ⚠ |
| v2 | 8,000 | ✅ holds | 8,000 | 100.0 | 5 | 1,009 | +8 | 10 | 2,400,000 / 2,400,000 | 100.0% | 13 |
| v2 | 16,000 | ✅ holds | 16,000 | 100.0 | 24 | 1,534 | -156 | 25 | 4,797,051 / 4,800,000 | 99.9% | 100 ⚠ |
| v2 | 24,000 | ✅ holds | 24,000 | 99.6 | 1,069 | 7,041 | -126 | 36 | 7,026,353 / 7,200,000 | 97.6% | 100 ⚠ |

### bifrost

| Round | Rate | Serving | achieved rps | ok% | p99 ms | RSS end MB | slope MB/min | host mem % | audit persisted / completed | audit % | gen_cpu% |
|--:|--:|---|--:|--:|--:|--:|--:|--:|--:|--:|--:|
| v1 | 2,000 | ✅ holds | 2,000 | 100.0 | 2 | 885 | +30 | 4 | 271,001 / 600,000 | 45.2% | 100 ⚠ |
| v1 | 4,000 | ✅ holds | 3,999 | 100.0 | 3 | 1,083 | +66 | 5 | 265,000 / 1,199,999 | 22.1% | 100 ⚠ |
| v1 | 8,000 | ✅ holds | 8,000 | 100.0 | 3 | 1,461 | +147 | 6 | 260,000 / 2,400,000 | 10.8% | 17 |
| v1 | 16,000 | ✅ holds | 16,000 | 100.0 | 14 | 3,012 | +548 | 11 | 224,000 / 4,800,000 | 4.7% | 28 |
| v1 | 24,000 | 🟠 overload | 24,000 | 100.0 | 7,454 | 8,821 | -833 | 52 | 80,000 / 7,200,000 | 1.1% | 100 ⚠ |
| v2 | 2,000 | ✅ holds | 2,000 | 100.0 | 2 | 887 | +36 | 4 | 266,000 / 600,000 | 44.3% | 100 ⚠ |
| v2 | 4,000 | ✅ holds | 4,000 | 100.0 | 3 | 1,064 | +70 | 5 | 266,000 / 1,200,000 | 22.2% | 100 ⚠ |
| v2 | 8,000 | ✅ holds | 8,000 | 100.0 | 3 | 1,471 | +141 | 6 | 260,000 / 2,400,000 | 10.8% | 100 ⚠ |
| v2 | 16,000 | ✅ holds | 16,000 | 100.0 | 15 | 3,062 | +769 | 11 | 222,000 / 4,800,000 | 4.6% | 27 |
| v2 | 24,000 | 🟠 overload | 24,000 | 100.0 | 6,733 | 6,802 | -1524 | 49 | 76,000 / 7,200,000 | 1.1% | 100 ⚠ |

### agentgateway

| Round | Rate | Serving | achieved rps | ok% | p99 ms | RSS end MB | slope MB/min | host mem % | audit persisted / completed | audit % | gen_cpu% |
|--:|--:|---|--:|--:|--:|--:|--:|--:|--:|--:|--:|
| v1 | 2,000 | ✅ holds | 2,000 | 100.0 | 1 | 39 | +0 | 2 | 600,000 / 600,000 | 100.0% | 100 ⚠ |
| v1 | 4,000 | ✅ holds | 4,000 | 100.0 | 2 | 49 | +0 | 2 | 1,200,000 / 1,200,000 | 100.0% | 100 ⚠ |
| v1 | 8,000 | ✅ holds | 8,000 | 100.0 | 3 | 66 | -46 | 2 | 2,400,000 / 2,400,000 | 100.0% | 10 |
| v1 | 16,000 | ✅ holds | 16,000 | 100.0 | 435 | 204 | -240 | 15 | 4,800,000 / 4,800,000 | 100.0% | 100 ⚠ |
| v1 | 24,000 | 🟠 overload | 24,000 | 100.0 | 2,760 | 7,342 | +955 | 25 | 7,200,000 / 7,200,000 | 100.0% | 99 ⚠ |
| v2 | 2,000 | ✅ holds | 2,000 | 100.0 | 1 | 39 | +0 | 2 | 600,000 / 600,000 | 100.0% | 6 |
| v2 | 4,000 | ✅ holds | 4,000 | 100.0 | 1 | 48 | +0 | 2 | 1,200,000 / 1,200,000 | 100.0% | 100 ⚠ |
| v2 | 8,000 | ✅ holds | 8,000 | 100.0 | 2 | 60 | -0 | 2 | 2,400,000 / 2,400,000 | 100.0% | 10 |
| v2 | 16,000 | 🟠 overload | 16,000 | 100.0 | 3,366 | 218 | -163 | 17 | 4,800,000 / 4,800,000 | 100.0% | 100 ⚠ |
| v2 | 24,000 | ✅ holds | 24,000 | 100.0 | 100 | 7,374 | +820 | 25 | 7,200,000 / 7,200,000 | 100.0% | 99 ⚠ |

### litellm

| Round | Rate | Serving | achieved rps | ok% | p99 ms | RSS end MB | slope MB/min | host mem % | audit persisted / completed | audit % | gen_cpu% |
|--:|--:|---|--:|--:|--:|--:|--:|--:|--:|--:|--:|
| v1 | 250 | ✅ holds | 250 | 100.0 | 17 | 11,259 | +60 | 45 | 75,000 / 75,000 | 100.0% | 100 ⚠ |
| v1 | 500 | ✅ holds | 500 | 100.0 | 57 | 11,615 | +66 | 53 | 150,000 / 150,000 | 100.0% | 100 ⚠ |
| v1 | 1,000 | 🔴 can't serve | 903 | 69.8 | 132,382 | 19,768 | +921 | 85 | 190,541 / 272,499 | 69.9% | 100 ⚠ |
| v1 | 2,000 | 🔴 can't serve | 1,326 | 53.0 | 178,782 | 14,036 | -126 | 94 | 229,077 / 408,093 | 56.1% | 100 ⚠ |
| v2 | 250 | ✅ holds | 250 | 100.0 | 18 | 11,234 | +36 | 44 | 75,000 / 75,000 | 100.0% | 100 ⚠ |
| v2 | 500 | ✅ holds | 500 | 100.0 | 66 | 11,516 | +70 | 49 | 150,000 / 150,000 | 100.0% | 100 ⚠ |
| v2 | 1,000 | ⚫ OOM | 893 | 67.0 | 137,887 | 19,398 | +1443 | 82 | 132,316 / 269,634 | 49.1% | 100 ⚠ |
| v2 | 2,000 | 🔴 can't serve | 1,224 | 52.3 | 208,142 | 16,735 | +922 | 93 | 149,791 / 379,057 | 39.5% | 100 ⚠ |

## Glossary

**Serving verdict** (re-derived from the raw numbers, per rate): **holds** = process alive AND p99 < 2 s
AND ok% ≥ 95 (serving normally); **overload** = alive but p99 ≥ 2 s or requests timing out (can't serve
in time); **can't serve** = stalled — its own RSS ballooned and p99 ran to tens of seconds; **OOM** =
process killed (host memory hit the ceiling), box auto-recovered. Audit record loss is **not** part of
this verdict — it is reported as its own column.

Phase A = open-loop arrival-rate ladder, 5 min/step, n=2 rounds; the serving ceiling is the highest rate
that holds in every round. Phase B = 30-min soak at a fixed rate with the backend PostgreSQL stopped
30 s at minute 15; it reports whether the gateway kept serving and **audit lost** = completed − persisted
(worst round). RSS = summed resident memory of the gateway's process set (nexus = gateway + hub + NATS).
audit % = persisted / completed. A `>10%` disagreement between Phase B rounds (above a small absolute
floor) triggers extra rounds until two agree.

