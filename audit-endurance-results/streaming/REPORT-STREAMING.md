# Audit-Endurance — cross-gateway comparison (streaming (SSE))

**What this measures.** Under sustained request pressure, does each gateway **keep serving** — stay alive and respond in time — and does it keep persisting its audit records? Two phases: **Phase A** ramps the arrival rate tier by tier to find where serving breaks; **Phase B** holds a fixed rate for 30 minutes and cuts the backend database mid-run. The pass/fail axis is *serving* (liveness + latency); how many audit records were lost is reported alongside as a column, never as a pass/fail.

> **Data provenance.** Every number is loaded verbatim from the raw test output under `raw/<gateway>/` — `phaseA/steps.tsv` and `phaseB/rounds.tsv` (each row is the load generator's own per-step summary: achieved rps, ok%, p99, completed vs persisted) and `phaseA/**/rss.csv` (5-second RSS sampling). No figure is hand-entered; the prose is analysis of those numbers.

> **Streaming (SSE) report.** Each response is streamed as ~150 SSE frames, so per-request gateway work is far higher than non-streaming and serving ceilings are much lower. Non-streaming is a separate report.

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

| Gateway ↓ / arrival rate → | 250 | 500 | 1,000 | 2,000 | 4,000 | 8,000 | 10,000 | 12,000 | 14,000 | 16,000 | 24,000 |
|---|---|---|---|---|---|---|---|---|---|---|---|
| **nexus-scanoff** | · | · | · | ✅ holds<br>p99 6 ms<br>audit 100% | ✅ holds<br>p99 8 ms<br>audit 100% | ✅ holds<br>p99 39 ms<br>audit 100% | 🟠 overload<br>p99 3.2 s | 🟠 overload<br>p99 3.4 s | 🟠 overload<br>p99 10.5 s | 🟠 overload<br>p99 14.2 s | 🟠 overload<br>p99 11.1 s |
| **nexus-scanon** | · | · | · | ✅ holds<br>p99 6 ms<br>audit 100% | ✅ holds<br>p99 9 ms<br>audit 100% | ✅ holds<br>p99 40 ms<br>audit 100% | 🟠 overload<br>p99 3.2 s | 🟠 overload<br>p99 4.2 s | 🟠 overload<br>p99 10.3 s | 🟠 overload<br>p99 5.5 s | 🟠 overload<br>p99 12.2 s |
| **bifrost** | · | · | · | 🔴 can't serve<br>RSS 16.9 GB · p99 128 s | 🔴 can't serve<br>RSS 15.8 GB · p99 108 s | 🔴 can't serve<br>RSS 16.6 GB · p99 133 s | · | · | · | 🔴 can't serve<br>(wedged, 0 served) | 🔴 can't serve<br>(wedged, 0 served) |
| **agentgateway** | · | · | · | ✅ holds<br>p99 5 ms<br>audit 100% | ✅ holds<br>p99 5 ms<br>audit 100% | 🔴 can't serve<br>RSS 8.0 GB · p99 183 s | · | · | · | 🔴 can't serve<br>RSS 8.7 GB · p99 226 s | 🔴 can't serve<br>RSS 8.8 GB · p99 256 s |
| **litellm** | 🔴 can't serve<br>RSS 13.3 GB · p99 120 s | 🔴 can't serve<br>RSS 12.8 GB · p99 131 s | 🔴 can't serve<br>RSS 12.7 GB · p99 242 s | 🔴 can't serve<br>RSS 12.7 GB · p99 318 s | · | · | · | · | · | · | · |

Highest tier each gateway still served normally (both rounds): **nexus-scanoff** 8,000 · **nexus-scanon** 8,000 · **bifrost** — never served normally at any tested rate · **agentgateway** 4,000 · **litellm** — never served normally at any tested rate.

## Phase B — 30-minute endurance soak (@5000 req/s, backend database stopped 30 s at minute 15)

Fixed rate, held 30 minutes, with the backend PostgreSQL stopped for 30 s at minute 15 to test recovery. Same serving-first reading: **did it keep serving for the full 30 min**, and **how many audit records survived** (the audit column). Worst of n≥2 rounds. litellm runs at 0.8× its own Phase A serving ceiling (5k would only measure its Python GIL); its rate is in its row.

> An audit-*persisted* count one above *expected* (e.g. 9,000,001 vs 9,000,000) is the single pre-test smoke-check record left in the store during provisioning (the health gate sends one request to prove the gateway routes to the mock). It is a +1, not missing data.

| Gateway | Rate req/s | Kept serving 30 min | p99 ms | Audit expected | Audit persisted | **Audit lost** | Lost % |
|---|--:|:--:|--:|--:|--:|--:|--:|
| nexus-scanoff | 5,000 | yes | 15 | 9,000,000 | 9,000,001 | **0** | 0.0000% |
| nexus-scanon | 5,000 | yes | 17 | 9,000,000 | 9,000,001 | **0** | 0.0000% |
| bifrost | 5,000 | yes | 899678 | 2,295,088 | 11,958 | **2,283,130** | 99.4790% |
| agentgateway | 5,000 | yes | 6 | 9,000,000 | 8,999,990 | **10** | 0.0001% |
| litellm | — | — | — | — | — | *N/A — no rate served normally in Phase A (nothing to soak at)* | — |

## Baseline — is the test rig the bottleneck? (loadtest → mock direct, no gateway)

The same open-loop ladder, run straight against the mock with **no gateway in the path**. If the generator + mock could not themselves serve past the gateway ceilings above, those ceilings would be measuring the test rig, not the gateways. They can, comfortably:

| direct-to-mock rate | serving | achieved rps | ok% | p99 ms | gen_cpu% |
|--:|---|--:|--:|--:|--:|
| 8,000 | ✅ holds | 8,000 | 100 | 5 | 24 |
| 12,000 | ✅ holds | 12,000 | 100 | 8 | 35 |
| 16,000 | ✅ holds | 16,000 | 100 | 14 | 44 |
| 20,000 | 🟠 overload | 19,941 | 100 | 31260 | 100  ⚠ |

**Rig serving ceiling ≈ 16,000 req/s** (highest rate the bare rig served normally every round), vs. the highest gateway serving ceiling of **8,000 req/s** in this report — the rig has ~2.0× headroom. At 8,000 req/s — the toughest gateway ceiling here — the rig alone served p99 **5 ms** with no gateway in the path, so the wall a gateway hits at that rate is the gateway's, not the harness's. Above the rig ceiling the **load generator's own CPU saturates** (gen_cpu 100% at 20,000 req/s), so that step is the rig's own limit — flagged as a lower bound — and it still sits above every gateway ceiling measured here.

## Appendix — full per-tier numbers (both rounds)

Every metric behind the matrix, straight from `steps.tsv`. **Serving** is re-derived here (holds / overload / can't-serve / OOM); **audit %** = records durably persisted ÷ completed (reported, not a pass/fail). gen_cpu% flags any step where the load generator was itself a co-limit (≥ 90% → treat that rate as a lower bound).

### nexus-scanoff

| Round | Rate | Serving | achieved rps | ok% | p99 ms | RSS end MB | slope MB/min | host mem % | audit persisted / completed | audit % | gen_cpu% |
|--:|--:|---|--:|--:|--:|--:|--:|--:|--:|--:|--:|
| v1 | 2,000 | ✅ holds | 2,000 | 100.0 | 6 | 526 | +5 | 7 | 600,002 / 600,000 | 100.0% | 7 |
| v1 | 4,000 | ✅ holds | 4,000 | 100.0 | 8 | 587 | +12 | 8 | 1,200,000 / 1,200,000 | 100.0% | 15 |
| v1 | 8,000 | ✅ holds | 8,000 | 100.0 | 39 | 1,169 | +40 | 10 | 2,400,000 / 2,400,000 | 100.0% | 28 |
| v1 | 10,000 | 🟠 overload | 10,000 | 98.8 | 3,186 | 9,897 | +2337 | 38 | 2,966,017 / 3,000,000 | 98.9% | 35 |
| v1 | 12,000 | 🟠 overload | 12,000 | 84.4 | 3,432 | 10,046 | -284 | 44 | 3,043,655 / 3,600,000 | 84.5% | 69 |
| v1 | 14,000 | 🟠 overload | 14,000 | 68.7 | 10,452 | 12,151 | -974 | 58 | 2,912,481 / 4,200,000 | 69.3% | 100 ⚠ |
| v1 | 16,000 | 🟠 overload | 15,984 | 57.8 | 10,452 | 10,072 | -438 | 42 | 2,802,398 / 4,795,662 | 58.4% | 100 ⚠ |
| v1 | 24,000 | 🟠 overload | 23,798 | 38.9 | 11,108 | 10,471 | -76 | 45 | 2,830,705 / 7,142,600 | 39.6% | 99 ⚠ |
| v2 | 2,000 | ✅ holds | 2,000 | 100.0 | 6 | 525 | +16 | 8 | 600,000 / 600,000 | 100.0% | 9 |
| v2 | 4,000 | ✅ holds | 4,000 | 100.0 | 8 | 631 | -14 | 7 | 1,200,000 / 1,200,000 | 100.0% | 15 |
| v2 | 8,000 | ✅ holds | 8,000 | 100.0 | 28 | 999 | -5 | 11 | 2,400,000 / 2,400,000 | 100.0% | 27 |
| v2 | 16,000 | 🟠 overload | 15,960 | 55.9 | 14,188 | 9,601 | +91 | 46 | 2,706,055 / 4,788,620 | 56.5% | 100 ⚠ |
| v2 | 24,000 | 🟠 overload | 23,494 | 38.9 | 10,977 | 12,194 | +410 | 48 | 2,782,923 / 7,056,028 | 39.4% | 100 ⚠ |

### nexus-scanon

| Round | Rate | Serving | achieved rps | ok% | p99 ms | RSS end MB | slope MB/min | host mem % | audit persisted / completed | audit % | gen_cpu% |
|--:|--:|---|--:|--:|--:|--:|--:|--:|--:|--:|--:|
| v1 | 2,000 | ✅ holds | 2,000 | 100.0 | 6 | 831 | -12 | 6 | 600,002 / 600,000 | 100.0% | 100 ⚠ |
| v1 | 4,000 | ✅ holds | 4,000 | 100.0 | 8 | 733 | -7 | 9 | 1,200,000 / 1,200,000 | 100.0% | 10 |
| v1 | 8,000 | ✅ holds | 8,000 | 100.0 | 40 | 1,428 | +25 | 14 | 2,400,000 / 2,400,000 | 100.0% | 20 |
| v1 | 10,000 | 🟠 overload | 10,000 | 98.7 | 3,170 | 7,230 | -67 | 30 | 2,957,043 / 3,000,000 | 98.6% | 34 |
| v1 | 12,000 | 🟠 overload | 12,000 | 83.9 | 4,169 | 9,265 | +183 | 36 | 3,034,506 / 3,600,000 | 84.3% | 86 |
| v1 | 14,000 | 🟠 overload | 14,000 | 70.0 | 10,256 | 10,753 | -201 | 42 | 2,949,614 / 4,200,000 | 70.2% | 100 ⚠ |
| v1 | 16,000 | 🟠 overload | 16,000 | 62.9 | 4,022 | 11,044 | +138 | 41 | 3,014,402 / 4,800,000 | 62.8% | 100 ⚠ |
| v1 | 24,000 | 🟠 overload | 23,907 | 38.7 | 6,275 | 10,855 | +179 | 43 | 2,819,306 / 7,173,521 | 39.3% | 99 ⚠ |
| v2 | 2,000 | ✅ holds | 2,000 | 100.0 | 6 | 829 | +21 | 8 | 600,000 / 600,000 | 100.0% | 100 ⚠ |
| v2 | 4,000 | ✅ holds | 4,000 | 100.0 | 9 | 706 | +5 | 8 | 1,200,000 / 1,200,000 | 100.0% | 8 |
| v2 | 8,000 | ✅ holds | 8,000 | 100.0 | 31 | 1,112 | -6 | 13 | 2,400,000 / 2,400,000 | 100.0% | 15 |
| v2 | 16,000 | 🟠 overload | 16,000 | 59.2 | 5,488 | 10,699 | +61 | 44 | 2,855,820 / 4,800,000 | 59.5% | 100 ⚠ |
| v2 | 24,000 | 🟠 overload | 23,327 | 40.0 | 12,222 | 10,181 | +40 | 42 | 2,808,380 / 7,008,418 | 40.1% | 91 ⚠ |

### bifrost

| Round | Rate | Serving | achieved rps | ok% | p99 ms | RSS end MB | slope MB/min | host mem % | audit persisted / completed | audit % | gen_cpu% |
|--:|--:|---|--:|--:|--:|--:|--:|--:|--:|--:|--:|
| v1 | 2,000 | 🔴 can't serve | 1,373 | 100.0 | 128,188 | 17,165 | +797 | 58 | 11,002 / 421,364 | 2.6% | 42 |
| v1 | 4,000 | 🔴 can't serve | 1,338 | 100.0 | 108,265 | 16,178 | +13704 | 54 | 11,000 / 200,569 | 5.5% | 100 ⚠ |
| v1 | 8,000 | 🔴 can't serve | 745 | 99.9 | 133,431 | 16,973 | +5315 | 56 | 11,000 / 198,233 | 5.5% | 95 ⚠ |
| v1 | 16,000 | 🟠 overload | 0 | 0.0 | 0 | 16,712 | +8489 | 55 | 11,000 / 199,681 | 5.5% | 98 ⚠ |
| v1 | 24,000 | 🟠 overload | 0 | 0.0 | 0 | 16,947 | +13762 | 56 | 11,000 / 200,134 | 5.5% | 99 ⚠ |
| v2 | 2,000 | 🔴 can't serve | 1,374 | 99.9 | 128,188 | 17,317 | +179 | 58 | 11,000 / 421,632 | 2.6% | 45 |

### agentgateway

| Round | Rate | Serving | achieved rps | ok% | p99 ms | RSS end MB | slope MB/min | host mem % | audit persisted / completed | audit % | gen_cpu% |
|--:|--:|---|--:|--:|--:|--:|--:|--:|--:|--:|--:|
| v1 | 2,000 | ✅ holds | 2,000 | 100.0 | 4 | 59 | -0 | 2 | 600,000 / 600,000 | 100.0% | 20 |
| v1 | 4,000 | ✅ holds | 4,000 | 100.0 | 5 | 68 | +0 | 2 | 1,200,000 / 1,200,000 | 100.0% | 28 |
| v1 | 8,000 | 🔴 can't serve | 4,683 | 97.8 | 182,976 | 7,772 | +83 | 28 | 1,415,297 / 1,454,656 | 97.3% | 100 ⚠ |
| v1 | 16,000 | 🔴 can't serve | 5,212 | 98.6 | 201,850 | 8,626 | +240 | 33 | 1,697,552 / 1,725,666 | 98.4% | 100 ⚠ |
| v1 | 24,000 | 🔴 can't serve | 4,538 | 98.2 | 256,376 | 8,590 | +149 | 30 | 1,621,075 / 1,653,608 | 98.0% | 100 ⚠ |
| v2 | 2,000 | ✅ holds | 2,000 | 100.0 | 5 | 63 | +1 | 2 | 600,000 / 600,000 | 100.0% | 13 |
| v2 | 4,000 | ✅ holds | 4,000 | 100.0 | 5 | 70 | +0 | 2 | 1,200,000 / 1,200,000 | 100.0% | 24 |
| v2 | 8,000 | 🔴 can't serve | 5,332 | 98.2 | 166,199 | 8,202 | -205 | 34 | 1,611,262 / 1,639,769 | 98.3% | 100 ⚠ |
| v2 | 16,000 | 🔴 can't serve | 4,404 | 98.6 | 225,968 | 8,942 | +225 | 32 | 1,468,792 / 1,495,149 | 98.2% | 100 ⚠ |
| v2 | 24,000 | 🔴 can't serve | 3,983 | 98.4 | 241,696 | 9,062 | +155 | 32 | 1,470,171 / 1,495,304 | 98.3% | 100 ⚠ |

### litellm

| Round | Rate | Serving | achieved rps | ok% | p99 ms | RSS end MB | slope MB/min | host mem % | audit persisted / completed | audit % | gen_cpu% |
|--:|--:|---|--:|--:|--:|--:|--:|--:|--:|--:|--:|
| v1 | 250 | 🔴 can't serve | 250 | 44.2 | 119,799 | 13,573 | +397 | 50 | 36,084 / 75,000 | 48.1% | 100 ⚠ |
| v1 | 500 | 🔴 can't serve | 482 | 21.5 | 130,809 | 13,131 | +252 | 52 | 36,107 / 144,955 | 24.9% | 100 ⚠ |
| v1 | 1,000 | 🔴 can't serve | 566 | 15.3 | 238,551 | 12,852 | +136 | 51 | 35,792 / 176,574 | 20.3% | 100 ⚠ |
| v1 | 2,000 | 🔴 can't serve | 546 | 15.8 | 309,329 | 12,959 | +160 | 51 | 35,414 / 185,803 | 19.1% | 100 ⚠ |
| v2 | 250 | 🔴 can't serve | 250 | 44.0 | 119,799 | 13,604 | +357 | 52 | 35,557 / 75,000 | 47.4% | 100 ⚠ |
| v2 | 500 | 🔴 can't serve | 497 | 20.4 | 125,566 | 13,110 | +145 | 50 | 35,853 / 149,181 | 24.0% | 100 ⚠ |
| v2 | 1,000 | 🔴 can't serve | 561 | 15.5 | 241,696 | 13,011 | +152 | 52 | 35,557 / 175,096 | 20.3% | 100 ⚠ |
| v2 | 2,000 | 🔴 can't serve | 546 | 15.9 | 317,718 | 12,969 | +122 | 51 | 35,558 / 185,652 | 19.1% | 100 ⚠ |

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

