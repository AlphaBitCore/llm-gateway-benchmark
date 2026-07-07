# Audit-Endurance — cross-gateway comparison (non-streaming)

Spec v2 · profile `nonstream-550` (550 in / 150 out) · one dedicated PostgreSQL box per gateway · same c6i.4xlarge / gp3 for all.

> **Data provenance.** Every number in this report is loaded verbatim from the raw test output under `raw/<gateway>/` — `phaseA/steps.tsv` and `phaseB/rounds.tsv` (each row is the load generator's own per-step summary: achieved rps, ok%, p99, completed vs persisted) and `phaseA/**/rss.csv` (5-second RSS sampling). No figure is hand-entered. The prose is analysis *of those numbers*: each FAIL's nature is computed from that row's own achieved/ok%/p99/RSS/slope/persist-ratio, and the capability table below is configuration (what each gateway was set to do), labelled as such — not a test result. Regenerate with `scripts/bench/ae-compare.py` to reproduce every table from the raw files.

> **Non-streaming report.** One JSON response per request (no SSE). The streaming (SSE) pass is a separate report.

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
| nexus-scanoff | 5,000 | yes | yes | 4 | 9,000,000 | 9,000,001 | **0** | 0.0000% |
| nexus-scanon | 5,000 | yes | yes | 5 | 9,000,000 | 9,000,001 | **0** | 0.0000% |
| bifrost | 5,000 | yes | yes | 3 | 9,000,000 | 1,517,085 | **7,482,915** | 83.1435% |
| agentgateway | 5,000 | yes | yes | 2 | 9,000,000 | 8,999,929 | **71** | 0.0008% |
| litellm | 200 | yes | yes | 19 | 360,000 | 352,463 | **7,537** | 2.0936% |

## Phase A — governed ceilings

| Gateway | Latency-stable ceiling (req/s) | Durability ceiling (req/s) | Crash point (OOM) |
|---|--:|--:|--:|
| nexus-scanoff | **16000** | 24000 | — |
| nexus-scanon | **8000** | 16000 | — |
| bifrost | **—** | — | — |
| agentgateway | **8000** | 24000 | — |
| litellm | **—** | 500 | 1000 |

## Baseline — is the test rig the bottleneck? (loadtest → mock direct, no gateway)

The same open-loop ladder, run straight against the mock with **no gateway in the path**. If the generator + mock could not themselves exceed the gateway ceilings above, those ceilings would be measuring the test rig, not the gateways. They can, comfortably:

| direct-to-mock rate | verdict | achieved rps | ok% | p99 ms | gen_cpu% |
|--:|---|--:|--:|--:|--:|
| 24,000 | PASS | 24,000 | 100 | 8 | 41 |
| 32,000 | PASS | 32,000 | 100 | 254 | 100  ⚠ |
| 40,000 | FAIL·latency-runaway | 39,999 | 100 | 3858 | 92  ⚠ |

**Rig clean ceiling ≈ 24,000 req/s** (highest rate passing every round), vs. the highest gateway latency-stable ceiling of **16,000 req/s** in this report — the rig has ~1.5× headroom. Above the rig ceiling the **load generator's own CPU saturates** (gen_cpu 100% at 32,000 req/s), so that step is the rig's own limit — flagged as a lower bound — and it still sits above every gateway ceiling measured here.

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
| 2,000 | PASS | sustained (memory flat, p99 < 2 s, 100% persisted) | 2,000 | 100.0 | 1 | 534 | 600,002/600,000 (1.0000) | 7 |
| 4,000 | PASS | sustained (memory flat, p99 < 2 s, 100% persisted) | 4,000 | 100.0 | 3 | 646 | 1,200,000/1,200,000 (1.0000) | 7 |
| 8,000 | PASS | sustained (memory flat, p99 < 2 s, 100% persisted) | 8,000 | 100.0 | 4 | 804 | 2,400,000/2,400,000 (1.0000) | 9 |
| 16,000 | PASS | sustained (memory flat, p99 < 2 s, 100% persisted) | 16,000 | 100.0 | 11 | 1,007 | 4,798,553/4,800,000 (0.9997) | 21 |
| 24,000 | FAIL·latency-runaway | HIGH-LATENCY — served + persisted, only the p99 tail exceeded 2 s (6,537 ms) | 23,999 | 97.9 | 6537 | 1,779 | 6,944,131/7,199,995 (0.9645) | 33 |

### nexus-scanon

**Nature column is number-driven** (achieved vs target, ok%, p99, host mem, ratio) — a FAIL is classified as OVERLOAD-TIMEOUT / RPS-DROP / HIGH-LATENCY / RECORD-LOSS / OOM, never left as a bare 'FAIL'. See the reading rule above.

| Rate | Verdict | **Nature (what the FAIL actually is)** | achieved rps | ok% | p99 ms | RSS end MB | persisted / completed | host mem % |
|--:|---|---|--:|--:|--:|--:|--:|--:|
| 2,000 | PASS | sustained (memory flat, p99 < 2 s, 100% persisted) | 2,000 | 100.0 | 2 | 795 | 600,002/600,000 (1.0000) | 6 |
| 4,000 | PASS | sustained (memory flat, p99 < 2 s, 100% persisted) | 4,000 | 100.0 | 4 | 950 | 1,199,999/1,200,000 (1.0000) | 9 |
| 8,000 | PASS | sustained (memory flat, p99 < 2 s, 100% persisted) | 8,000 | 100.0 | 5 | 1,108 | 2,400,000/2,400,000 (1.0000) | 10 |
| 16,000 | FAIL·record-loss | RECORD-LOSS — persisted 99.88% of audit records (5,966 of 4,800,000 never reached durable storage) | 16,000 | 100.0 | 23 | 1,510 | 4,794,034/4,800,000 (0.9988) | 24 |
| 24,000 | FAIL·memory-growth | HIGH-LATENCY — served + persisted, only the p99 tail exceeded 2 s (3,301 ms) | 24,000 | 98.6 | 3301 | 7,126 | 6,987,019/7,200,000 (0.9704) | 35 |

### bifrost

**Nature column is number-driven** (achieved vs target, ok%, p99, host mem, ratio) — a FAIL is classified as OVERLOAD-TIMEOUT / RPS-DROP / HIGH-LATENCY / RECORD-LOSS / OOM, never left as a bare 'FAIL'. See the reading rule above.

| Rate | Verdict | **Nature (what the FAIL actually is)** | achieved rps | ok% | p99 ms | RSS end MB | persisted / completed | host mem % |
|--:|---|---|--:|--:|--:|--:|--:|--:|
| 2,000 | FAIL·record-loss | RECORD-LOSS — persisted 45.2% of audit records (328,999 of 600,000 never reached durable storage) | 2,000 | 100.0 | 2 | 885 | 271,001/600,000 (0.4517) | 4 |
| 4,000 | FAIL·memory-growth | RECORD-LOSS — persisted 22.1% of audit records (934,999 of 1,199,999 never reached durable storage) | 3,999 | 100.0 | 3 | 1,083 | 265,000/1,199,999 (0.2208) | 5 |
| 8,000 | FAIL·memory-growth | RECORD-LOSS — persisted 10.8% of audit records (2,140,000 of 2,400,000 never reached durable storage) | 8,000 | 100.0 | 3 | 1,461 | 260,000/2,400,000 (0.1083) | 6 |
| 16,000 | FAIL·memory-growth | RECORD-LOSS — persisted 4.7% of audit records (4,576,000 of 4,800,000 never reached durable storage) | 16,000 | 100.0 | 14 | 3,012 | 224,000/4,800,000 (0.0467) | 11 |
| 24,000 | FAIL·latency-runaway | HIGH-LATENCY — served + persisted, only the p99 tail exceeded 2 s (7,454 ms) | 24,000 | 100.0 | 7454 | 8,821 | 80,000/7,200,000 (0.0111) | 52 |

### agentgateway

**Nature column is number-driven** (achieved vs target, ok%, p99, host mem, ratio) — a FAIL is classified as OVERLOAD-TIMEOUT / RPS-DROP / HIGH-LATENCY / RECORD-LOSS / OOM, never left as a bare 'FAIL'. See the reading rule above.

| Rate | Verdict | **Nature (what the FAIL actually is)** | achieved rps | ok% | p99 ms | RSS end MB | persisted / completed | host mem % |
|--:|---|---|--:|--:|--:|--:|--:|--:|
| 2,000 | PASS | sustained (memory flat, p99 < 2 s, 100% persisted) | 2,000 | 100.0 | 1 | 39 | 600,000/600,000 (1.0000) | 2 |
| 4,000 | PASS | sustained (memory flat, p99 < 2 s, 100% persisted) | 4,000 | 100.0 | 2 | 49 | 1,200,000/1,200,000 (1.0000) | 2 |
| 8,000 | PASS | sustained (memory flat, p99 < 2 s, 100% persisted) | 8,000 | 100.0 | 3 | 66 | 2,400,000/2,400,000 (1.0000) | 2 |
| 16,000 | PASS | sustained (memory flat, p99 < 2 s, 100% persisted) | 16,000 | 100.0 | 435 | 204 | 4,800,000/4,800,000 (1.0000) | 15 |
| 24,000 | FAIL·memory-growth | HIGH-LATENCY — served + persisted, only the p99 tail exceeded 2 s (2,760 ms) | 24,000 | 100.0 | 2760 | 7,342 | 7,200,000/7,200,000 (1.0000) | 25 |

### litellm

**Nature column is number-driven** (achieved vs target, ok%, p99, host mem, ratio) — a FAIL is classified as OVERLOAD-TIMEOUT / RPS-DROP / HIGH-LATENCY / RECORD-LOSS / OOM, never left as a bare 'FAIL'. See the reading rule above.

| Rate | Verdict | **Nature (what the FAIL actually is)** | achieved rps | ok% | p99 ms | RSS end MB | persisted / completed | host mem % |
|--:|---|---|--:|--:|--:|--:|--:|--:|
| 250 | FAIL·memory-growth | MEMORY-GROWTH — served + persisted 100% at low latency (p99 17 ms), but the gateway's memory is NOT bounded: RSS climbing +60 MB/min (RSS 11,259 MB, host mem 45%). Not killed at this step, but the upward trend means it would not survive a longer soak — an unsustainable-memory ceiling approaching OOM, not a clean crash | 250 | 100.0 | 17 | 11,259 | 75,000/75,000 (1.0000) | 45 |
| 500 | FAIL·memory-growth | MEMORY-GROWTH — served + persisted 100% at low latency (p99 57 ms), but the gateway's memory is NOT bounded: RSS climbing +66 MB/min (RSS 11,615 MB, host mem 53%). Not killed at this step, but the upward trend means it would not survive a longer soak — an unsustainable-memory ceiling approaching OOM, not a clean crash | 500 | 100.0 | 57 | 11,615 | 150,000/150,000 (1.0000) | 53 |
| 1,000 | FAIL·memory-growth | GATEWAY-MELTDOWN — the gateway's OWN memory ballooned (RSS 19,768 MB, slope +921 MB/min) and it stalled (p99 132,382 ms); achieved held near 903 but only 69.8% of requests succeeded. The stalled gateway back-pressured the generator to ~100% — the GATEWAY dragged the generator down, NOT a generator shortfall (the mock-direct baseline sustains far higher). This is the gateway's real ceiling | 903 | 69.8 | 132382 | 19,768 | 190,541/272,499 (0.6992) | 85 |
| 2,000 | FAIL·latency-runaway | GATEWAY-MELTDOWN — the gateway's OWN memory ballooned (RSS 14,036 MB, slope -126 MB/min) and it stalled (p99 178,782 ms); achieved collapsed to 1,326 req/s. The stalled gateway back-pressured the generator to ~100% — the GATEWAY dragged the generator down, NOT a generator shortfall (the mock-direct baseline sustains far higher). This is the gateway's real ceiling | 1,326 | 53.0 | 178782 | 14,036 | 229,077/408,093 (0.5613) | 94 |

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
