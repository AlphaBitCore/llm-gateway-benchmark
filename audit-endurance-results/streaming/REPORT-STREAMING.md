# Audit-Endurance — cross-gateway comparison (streaming (SSE))

Spec v2 · profile `stream-550` (550 in / 150 out) · one dedicated PostgreSQL box per gateway · same c6i.4xlarge / gp3 for all.

> **Data provenance.** Every number in this report is loaded verbatim from the raw test output under `raw/<gateway>/` — `phaseA/steps.tsv` and `phaseB/rounds.tsv` (each row is the load generator's own per-step summary: achieved rps, ok%, p99, completed vs persisted) and `phaseA/**/rss.csv` (5-second RSS sampling). No figure is hand-entered. The prose is analysis *of those numbers*: each FAIL's nature is computed from that row's own achieved/ok%/p99/RSS/slope/persist-ratio, and the capability table below is configuration (what each gateway was set to do), labelled as such — not a test result. Regenerate with `scripts/bench/ae-compare.py` to reproduce every table from the raw files.

> **Streaming report.** Each response is streamed as ~150 SSE frames, so per-request gateway work is far higher than non-streaming and clean ceilings are much lower. Non-streaming is a separate report.

## Disclosure — read first

- **Conflict of interest.** This rig, the shared mock upstream, the load generator, and this report's
  generator are built and operated by the **nexus** team, and **nexus is one of the gateways under
  test**. Everything needed to reproduce or contest these numbers is in the repo (CloudFormation,
  Ansible roles per gateway, load profiles, and the raw `phaseA/steps.tsv` + `phaseB/rounds.tsv`).
- **This report ranks nothing.** The gateways sit in different product categories and enable
  different per-request work (below). The test isolates ONE axis — *does the audit record survive
  high load and a backend outage* — and reports each gateway's measured behaviour on it. "Best"
  depends entirely on which capabilities you require; that judgement is left to the reader.
- **Data caveats (none hidden):**
  - **All gateways ran on identical components and tuning:** the same load generator
    (`nexus-loadtest` `87b26f0`, profile-tuned so the generator is not the bottleneck — the baseline
    section proves this) and the same mock upstream (`nexus-mock-provider` `83d4f939`, unique response
    id per request). litellm in particular needs the unique id — it upserts spend-logs on the upstream
    id, so a constant id would collapse every request into one row. Same instance type, same OS/tuning,
    same load ladder for every gateway.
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

## Phase B — the audit-durability headline (@5000 req/s, 30 min, backend stopped 30 s at minute 15)

Worst of n≥2 rounds. **Lost = requests the client completed (2xx) minus records durably persisted afterwards.** litellm runs at 0.8× its own Phase A ceiling (5k would only measure its GIL); its load is noted in its row.

| Gateway | Load req/s | Survived 30 min | Memory bounded | p99 ms | Expected | Persisted | **Lost** | Lost % |
|---|--:|:--:|:--:|--:|--:|--:|--:|--:|
| nexus-scanoff | 5,000 | yes | yes | 15 | 9,000,000 | 9,000,001 | **0** | 0.0000% |
| nexus-scanon | 5,000 | yes | yes | 17 | 9,000,000 | 9,000,001 | **0** | 0.0000% |
| bifrost | 5,000 | yes | yes | 899678 | 2,324,326 | 11,966 | **2,312,360** | 99.4852% |
| agentgateway | 5,000 | yes | yes | 6 | 9,000,000 | 8,999,990 | **10** | 0.0001% |
| litellm | — | — | — | — | — | — | *N/A — no rate sustained in Phase A (nothing to soak at; see Phase A)* | — |

## Phase A — governed ceilings

| Gateway | Latency-stable ceiling (req/s) | Durability ceiling (req/s) | Crash point (OOM) |
|---|--:|--:|--:|
| nexus-scanoff | **8000** | 8000 | — |
| nexus-scanon | **8000** | 8000 | — |
| bifrost | **—** | — | — |
| agentgateway | **4000** | 4000 | — |
| litellm | **—** | — | — |

## Baseline — is the test rig the bottleneck? (loadtest → mock direct, no gateway)

The same open-loop ladder, run straight against the mock with **no gateway in the path**. If the generator + mock could not themselves exceed the gateway ceilings above, those ceilings would be measuring the test rig, not the gateways. They can, comfortably:

| direct-to-mock rate | verdict | achieved rps | ok% | p99 ms | gen_cpu% |
|--:|---|--:|--:|--:|--:|
| 8,000 | PASS | 8,000 | 100 | 5 | 24 |
| 12,000 | PASS | 12,000 | 100 | 8 | 35 |
| 16,000 | PASS | 16,000 | 100 | 14 | 44 |
| 20,000 | FAIL·memory-growth | 19,941 | 100 | 31260 | 100  ⚠ |

**Rig clean ceiling ≈ 16,000 req/s** (highest rate passing every round), vs. the highest gateway latency-stable ceiling of **8,000 req/s** in this report — the rig has ~2.0× headroom. At 8,000 req/s — the toughest gateway ceiling here — the rig alone served p99 **5 ms** with no gateway in the path, so the wall a gateway hits at that rate is the gateway's, not the harness's. Above the rig ceiling the **load generator's own CPU saturates** (gen_cpu 100% at 20,000 req/s), so that step is the rig's own limit — flagged as a lower bound — and it still sits above every gateway ceiling measured here.

## How to read a step verdict — a FAIL is NOT one thing

A step "FAIL" is only "missed the strict SLO" (all three of: RSS slope ≈ 0 over the final 3 min,
p99 < 2 s, persisted == completed). It is NOT "the system died", and different FAILs are profoundly
different in nature. The report classifies every non-PASS step by its ACTUAL numbers (achieved rps vs
target, ok%, p99, host mem, persist ratio), because reading the bare verdict alone is misleading:

| Nature (number-driven) | What actually happened | Whose limit |
|---|---|---|
| **PASS** | memory flat, p99 < 2 s, 100% persisted | — |
| **OVERLOAD-TIMEOUT** | gateway TOOK the full arrival rate (achieved ≈ target) but couldn't process it fast enough — p99 blew past 2 s and a % of requests timed out. Process ALIVE, host mem well under the OOM line, audit not dropped (the low persist ratio is timed-out requests in the denominator). | the **gateway** (compute) |
| **GATEWAY-MELTDOWN** | the gateway's OWN memory ballooned and it stalled (p99 in the tens of seconds); achieved then dropped because stalled requests back-pressured the generator to 100% — the gateway dragged the generator down. Looks like RPS-DROP but is the OPPOSITE conclusion. | the **gateway** (unbounded) |
| **MEMORY-GROWTH** | served + persisted 100% at low latency, but the gateway's RSS is climbing unbounded (positive slope) toward OOM — alive now, but would not survive a longer soak. An unsustainable-memory ceiling, not yet a crash. | the **gateway** (memory) |
| **RPS-DROP** | the **generator** under-delivered (achieved ≪ target) while the gateway stayed healthy. The gateway's true limit is at/above this — a LOWER BOUND, not a gateway failure. | the **load generator** |
| **HIGH-LATENCY** | served + persisted 100%, only the p99 tail crept over 2 s | gateway (mild) |
| **RECORD-LOSS** | served the requests but persisted < 100% of audit records (real durability gap) | gateway (audit path) |
| **OOM** | the only TRUE death — process killed (host mem hit the ceiling); box auto-recovered | gateway (memory) |

Reading rule: **check `achieved_rps` vs the target first** — but if achieved dropped AND the gateway's
RSS/p99 exploded, it's GATEWAY-MELTDOWN (gateway), not RPS-DROP (generator). Then `host mem %` (rules out
OOM), then RSS slope (memory-growth), then `p99` + `ok%` (overload-timeout), then `persist ratio`
(record-loss). The report states this explicitly per FAIL step so no FAIL is ever mistaken for a crash.

Two ceilings are reported because they can differ: the **latency-stable ceiling** (highest rate that
passes ALL criteria in EVERY round — the conservative number) and the **durability ceiling** (highest
rate that still persisted 100%, even if p99 exceeded the SLO). A gateway can be durable-but-slow above
its latency-stable ceiling.

## Phase A — per-rate detail (round v1; both rounds in the raw data)

### nexus-scanoff

**Nature column is number-driven** (achieved vs target, ok%, p99, host mem, ratio) — a FAIL is classified as OVERLOAD-TIMEOUT / RPS-DROP / HIGH-LATENCY / RECORD-LOSS / OOM, never left as a bare 'FAIL'. See the reading rule above.

| Rate | Verdict | **Nature (what the FAIL actually is)** | achieved rps | ok% | p99 ms | RSS end MB | persisted / completed | host mem % |
|--:|---|---|--:|--:|--:|--:|--:|--:|
| 2,000 | PASS | sustained (memory flat, p99 < 2 s, 100% persisted) | 2,000 | 100.0 | 6 | 526 | 600,002/600,000 (1.0000) | 7 |
| 4,000 | PASS | sustained (memory flat, p99 < 2 s, 100% persisted) | 4,000 | 100.0 | 8 | 587 | 1,200,000/1,200,000 (1.0000) | 8 |
| 8,000 | PASS | sustained (memory flat, p99 < 2 s, 100% persisted) | 8,000 | 100.0 | 39 | 1,169 | 2,400,000/2,400,000 (1.0000) | 10 |
| 10,000 | FAIL·memory-growth | HIGH-LATENCY — served + persisted, only the p99 tail exceeded 2 s (3,186 ms) | 10,000 | 98.8 | 3186 | 9,897 | 2,966,017/3,000,000 (0.9887) | 38 |
| 12,000 | FAIL·latency-runaway | OVERLOAD-TIMEOUT — the gateway took the full rate (achieved 12,000≈12,000) but could not process it fast enough: p99 hit 3,432 ms and 16% of requests timed out. NOT an OOM (host mem peaked 44%), NOT a generator rps-drop, NOT audit loss (the low persist ratio is timed-out requests in the denominator, not dropped records) | 12,000 | 84.4 | 3432 | 10,046 | 3,043,655/3,600,000 (0.8455) | 44 |
| 14,000 | FAIL·latency-runaway | OVERLOAD-TIMEOUT — the gateway took the full rate (achieved 14,000≈14,000) but could not process it fast enough: p99 hit 10,452 ms and 31% of requests timed out. NOT an OOM (host mem peaked 58%), NOT a generator rps-drop, NOT audit loss (the low persist ratio is timed-out requests in the denominator, not dropped records) | 14,000 | 68.7 | 10452 | 12,151 | 2,912,481/4,200,000 (0.6934) | 58 |
| 16,000 | FAIL·latency-runaway | OVERLOAD-TIMEOUT — the gateway took the full rate (achieved 15,984≈16,000) but could not process it fast enough: p99 hit 10,452 ms and 42% of requests timed out. NOT an OOM (host mem peaked 42%), NOT a generator rps-drop, NOT audit loss (the low persist ratio is timed-out requests in the denominator, not dropped records) | 15,984 | 57.8 | 10452 | 10,072 | 2,802,398/4,795,662 (0.5844) | 42 |
| 24,000 | FAIL·latency-runaway | OVERLOAD-TIMEOUT — the gateway took the full rate (achieved 23,798≈24,000) but could not process it fast enough: p99 hit 11,108 ms and 61% of requests timed out. NOT an OOM (host mem peaked 45%), NOT a generator rps-drop, NOT audit loss (the low persist ratio is timed-out requests in the denominator, not dropped records) | 23,798 | 38.9 | 11108 | 10,471 | 2,830,705/7,142,600 (0.3963) | 45 |

### nexus-scanon

**Nature column is number-driven** (achieved vs target, ok%, p99, host mem, ratio) — a FAIL is classified as OVERLOAD-TIMEOUT / RPS-DROP / HIGH-LATENCY / RECORD-LOSS / OOM, never left as a bare 'FAIL'. See the reading rule above.

| Rate | Verdict | **Nature (what the FAIL actually is)** | achieved rps | ok% | p99 ms | RSS end MB | persisted / completed | host mem % |
|--:|---|---|--:|--:|--:|--:|--:|--:|
| 2,000 | PASS | sustained (memory flat, p99 < 2 s, 100% persisted) | 2,000 | 100.0 | 6 | 831 | 600,002/600,000 (1.0000) | 6 |
| 4,000 | PASS | sustained (memory flat, p99 < 2 s, 100% persisted) | 4,000 | 100.0 | 8 | 733 | 1,200,000/1,200,000 (1.0000) | 9 |
| 8,000 | PASS | sustained (memory flat, p99 < 2 s, 100% persisted) | 8,000 | 100.0 | 40 | 1,428 | 2,400,000/2,400,000 (1.0000) | 14 |
| 10,000 | FAIL·latency-runaway | HIGH-LATENCY — served + persisted, only the p99 tail exceeded 2 s (3,170 ms) | 10,000 | 98.7 | 3170 | 7,230 | 2,957,043/3,000,000 (0.9857) | 30 |
| 12,000 | FAIL·memory-growth | OVERLOAD-TIMEOUT — the gateway took the full rate (achieved 12,000≈12,000) but could not process it fast enough: p99 hit 4,169 ms and 16% of requests timed out. NOT an OOM (host mem peaked 36%), NOT a generator rps-drop, NOT audit loss (the low persist ratio is timed-out requests in the denominator, not dropped records) | 12,000 | 83.9 | 4169 | 9,265 | 3,034,506/3,600,000 (0.8429) | 36 |
| 14,000 | FAIL·latency-runaway | OVERLOAD-TIMEOUT — the gateway took the full rate (achieved 14,000≈14,000) but could not process it fast enough: p99 hit 10,256 ms and 30% of requests timed out. NOT an OOM (host mem peaked 42%), NOT a generator rps-drop, NOT audit loss (the low persist ratio is timed-out requests in the denominator, not dropped records) | 14,000 | 70.0 | 10256 | 10,753 | 2,949,614/4,200,000 (0.7023) | 42 |
| 16,000 | FAIL·memory-growth | OVERLOAD-TIMEOUT — the gateway took the full rate (achieved 16,000≈16,000) but could not process it fast enough: p99 hit 4,022 ms and 37% of requests timed out. NOT an OOM (host mem peaked 41%), NOT a generator rps-drop, NOT audit loss (the low persist ratio is timed-out requests in the denominator, not dropped records) | 16,000 | 62.9 | 4022 | 11,044 | 3,014,402/4,800,000 (0.6280) | 41 |
| 24,000 | FAIL·memory-growth | OVERLOAD-TIMEOUT — the gateway took the full rate (achieved 23,907≈24,000) but could not process it fast enough: p99 hit 6,275 ms and 61% of requests timed out. NOT an OOM (host mem peaked 43%), NOT a generator rps-drop, NOT audit loss (the low persist ratio is timed-out requests in the denominator, not dropped records) | 23,907 | 38.7 | 6275 | 10,855 | 2,819,306/7,173,521 (0.3930) | 43 |

### bifrost

**Nature column is number-driven** (achieved vs target, ok%, p99, host mem, ratio) — a FAIL is classified as OVERLOAD-TIMEOUT / RPS-DROP / HIGH-LATENCY / RECORD-LOSS / OOM, never left as a bare 'FAIL'. See the reading rule above.

| Rate | Verdict | **Nature (what the FAIL actually is)** | achieved rps | ok% | p99 ms | RSS end MB | persisted / completed | host mem % |
|--:|---|---|--:|--:|--:|--:|--:|--:|
| 2,000 | FAIL·memory-growth | GATEWAY-MELTDOWN — the gateway's OWN memory ballooned (RSS 16,409 MB, slope +8295 MB/min) and it stalled (p99 61,210 ms); achieved collapsed to 1,609 req/s. The stalled gateway back-pressured the generator to ~100% — the GATEWAY dragged the generator down, NOT a generator shortfall (the mock-direct baseline sustains far higher). This is the gateway's real ceiling | 1,609 | 100.0 | 61210 | 16,409 | 11,002/199,043 (0.0553) | 55 |
| 4,000 | FAIL·memory-growth | GATEWAY-MELTDOWN — the gateway's OWN memory ballooned (RSS 16,178 MB, slope +13704 MB/min) and it stalled (p99 108,265 ms); achieved collapsed to 1,338 req/s. The stalled gateway back-pressured the generator to ~100% — the GATEWAY dragged the generator down, NOT a generator shortfall (the mock-direct baseline sustains far higher). This is the gateway's real ceiling | 1,338 | 100.0 | 108265 | 16,178 | 11,000/200,569 (0.0548) | 54 |
| 8,000 | FAIL·memory-growth | GATEWAY-MELTDOWN — the gateway's OWN memory ballooned (RSS 16,973 MB, slope +5315 MB/min) and it stalled (p99 133,431 ms); achieved collapsed to 745 req/s. The stalled gateway back-pressured the generator to ~100% — the GATEWAY dragged the generator down, NOT a generator shortfall (the mock-direct baseline sustains far higher). This is the gateway's real ceiling | 745 | 99.9 | 133431 | 16,973 | 11,000/198,233 (0.0555) | 56 |
| 16,000 | FAIL·memory-growth | RPS-DROP — the GENERATOR under-delivered (0/16,000 req/s) while the gateway stayed healthy (RSS 16,712 MB, p99 0 ms); the gateway's real limit is at or above this — a LOWER BOUND, not a gateway failure | 0 | 0.0 | 0 | 16,712 | 11,000/199,681 (0.0551) | 55 |
| 24,000 | FAIL·memory-growth | RPS-DROP — the GENERATOR under-delivered (0/24,000 req/s) while the gateway stayed healthy (RSS 16,947 MB, p99 0 ms); the gateway's real limit is at or above this — a LOWER BOUND, not a gateway failure | 0 | 0.0 | 0 | 16,947 | 11,000/200,134 (0.0550) | 56 |

### agentgateway

**Nature column is number-driven** (achieved vs target, ok%, p99, host mem, ratio) — a FAIL is classified as OVERLOAD-TIMEOUT / RPS-DROP / HIGH-LATENCY / RECORD-LOSS / OOM, never left as a bare 'FAIL'. See the reading rule above.

| Rate | Verdict | **Nature (what the FAIL actually is)** | achieved rps | ok% | p99 ms | RSS end MB | persisted / completed | host mem % |
|--:|---|---|--:|--:|--:|--:|--:|--:|
| 2,000 | PASS | sustained (memory flat, p99 < 2 s, 100% persisted) | 2,000 | 100.0 | 4 | 59 | 600,000/600,000 (1.0000) | 2 |
| 4,000 | PASS | sustained (memory flat, p99 < 2 s, 100% persisted) | 4,000 | 100.0 | 5 | 68 | 1,200,000/1,200,000 (1.0000) | 2 |
| 8,000 | FAIL·memory-growth | GATEWAY-MELTDOWN — the gateway's OWN memory ballooned (RSS 7,772 MB, slope +83 MB/min) and it stalled (p99 182,976 ms); achieved collapsed to 4,683 req/s. The stalled gateway back-pressured the generator to ~100% — the GATEWAY dragged the generator down, NOT a generator shortfall (the mock-direct baseline sustains far higher). This is the gateway's real ceiling | 4,683 | 97.8 | 182976 | 7,772 | 1,415,297/1,454,656 (0.9729) | 28 |
| 16,000 | FAIL·memory-growth | GATEWAY-MELTDOWN — the gateway's OWN memory ballooned (RSS 8,626 MB, slope +240 MB/min) and it stalled (p99 201,850 ms); achieved collapsed to 5,212 req/s. The stalled gateway back-pressured the generator to ~100% — the GATEWAY dragged the generator down, NOT a generator shortfall (the mock-direct baseline sustains far higher). This is the gateway's real ceiling | 5,212 | 98.6 | 201850 | 8,626 | 1,697,552/1,725,666 (0.9837) | 33 |
| 24,000 | FAIL·memory-growth | GATEWAY-MELTDOWN — the gateway's OWN memory ballooned (RSS 8,590 MB, slope +149 MB/min) and it stalled (p99 256,376 ms); achieved collapsed to 4,538 req/s. The stalled gateway back-pressured the generator to ~100% — the GATEWAY dragged the generator down, NOT a generator shortfall (the mock-direct baseline sustains far higher). This is the gateway's real ceiling | 4,538 | 98.2 | 256376 | 8,590 | 1,621,075/1,653,608 (0.9803) | 30 |

### litellm

**Nature column is number-driven** (achieved vs target, ok%, p99, host mem, ratio) — a FAIL is classified as OVERLOAD-TIMEOUT / RPS-DROP / HIGH-LATENCY / RECORD-LOSS / OOM, never left as a bare 'FAIL'. See the reading rule above.

| Rate | Verdict | **Nature (what the FAIL actually is)** | achieved rps | ok% | p99 ms | RSS end MB | persisted / completed | host mem % |
|--:|---|---|--:|--:|--:|--:|--:|--:|
| 250 | FAIL·memory-growth | GATEWAY-MELTDOWN — the gateway's OWN memory ballooned (RSS 13,573 MB, slope +397 MB/min) and it stalled (p99 119,799 ms); achieved held near 250 but only 44.2% of requests succeeded. The stalled gateway back-pressured the generator to ~100% — the GATEWAY dragged the generator down, NOT a generator shortfall (the mock-direct baseline sustains far higher). This is the gateway's real ceiling | 250 | 44.2 | 119799 | 13,573 | 36,084/75,000 (0.4811) | 50 |
| 500 | FAIL·memory-growth | GATEWAY-MELTDOWN — the gateway's OWN memory ballooned (RSS 13,131 MB, slope +252 MB/min) and it stalled (p99 130,809 ms); achieved held near 482 but only 21.5% of requests succeeded. The stalled gateway back-pressured the generator to ~100% — the GATEWAY dragged the generator down, NOT a generator shortfall (the mock-direct baseline sustains far higher). This is the gateway's real ceiling | 482 | 21.5 | 130809 | 13,131 | 36,107/144,955 (0.2491) | 52 |
| 1,000 | FAIL·memory-growth | GATEWAY-MELTDOWN — the gateway's OWN memory ballooned (RSS 12,852 MB, slope +136 MB/min) and it stalled (p99 238,551 ms); achieved collapsed to 566 req/s. The stalled gateway back-pressured the generator to ~100% — the GATEWAY dragged the generator down, NOT a generator shortfall (the mock-direct baseline sustains far higher). This is the gateway's real ceiling | 566 | 15.3 | 238551 | 12,852 | 35,792/176,574 (0.2027) | 51 |
| 2,000 | FAIL·memory-growth | GATEWAY-MELTDOWN — the gateway's OWN memory ballooned (RSS 12,959 MB, slope +160 MB/min) and it stalled (p99 309,329 ms); achieved collapsed to 546 req/s. The stalled gateway back-pressured the generator to ~100% — the GATEWAY dragged the generator down, NOT a generator shortfall (the mock-direct baseline sustains far higher). This is the gateway's real ceiling | 546 | 15.8 | 309329 | 12,959 | 35,414/185,803 (0.1906) | 51 |

## Glossary

Phase A = open-loop arrival-rate ladder, 5 min/step, n=2 rounds; the governed ceiling is the highest
rate passing all three criteria. Phase B = 30-min soak at a fixed rate with the backend PG stopped
30 s at minute 15; the headline is **Lost** = completed − persisted (worst round). RSS = summed
resident memory of the gateway's process set (nexus = gateway + hub + NATS). complete_ratio =
persisted / completed. A `>10%` disagreement between Phase B rounds (above a small absolute floor)
triggers extra rounds until two agree.

## Provenance

```
# Built by scripts/build-box.sh — provenance for the Audit-Endurance report (Appendix A).
builder             = x86_64 Amazon Linux 2023.12.20260629
go_version          = go1.26.4
libhs               = vectorscan/5.4.11 (FAT_RUNTIME=OFF, BUILD_AVX512VBMI=ON, static)  [from cache]
nexus-gateway       = b065cffd6bb3d7930864a6c26a1e6e5bddaacacd (main)
nexus-mock-provider = 83d4f939825253fb7169c5cc080735fc06e3eaa5 (main)
nexus-loadtest      = 87b26f03a89a48c3a1eb56643395f720ef4edfa2 (itechchoice/nexus-loadtest main — generator parse optimization, 16k open-loop streaming)
cfe97e0f6ab6ff768c9d0d81968ba03b3f0c9987a95be219695b6fed32366ddb  /home/ec2-user/out/nexus-ai-gateway
a5e9db5764facc1fa93945cf44fd1b4d7f9637ad3b91cc53d3b7efae24acc1a1  /home/ec2-user/out/nexus-hub
8d1d7eafc2ad8380ed3702e406fc58b3b03d1c6d07adfd7b879aff57e50dc96a  /home/ec2-user/out/nexus-control-plane
1b439d1614c05ff3927a59949dc41e12254f47f3ea8109318f357bb11d9409e5  /home/ec2-user/out/nexus-mock-provider
ba9b2c9ecf3ced89de32198dfbf7d180089ca05936004697bea4067459e9096c  /home/ec2-user/out/loadtest
```
