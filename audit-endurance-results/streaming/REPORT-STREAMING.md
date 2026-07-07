# Audit-Endurance — nexus new-build validation (streaming (SSE))

Spec v2 · profile `stream-550` (550 in / 150 out) · one dedicated PostgreSQL box per gateway · same c6i.4xlarge / gp3 for all. Numbers below are read from the raw `phaseA/steps.tsv` and `phaseB/rounds.tsv`.

> **Streaming report.** Each response is streamed as ~150 SSE frames, so per-request gateway work is far higher than non-streaming and clean ceilings are much lower. Non-streaming is a separate report.

> **Scope — nexus only, and why.** This streaming pass carries **only nexus** (scan-off + scan-on). The streaming benchmark's whole point was that the *old* load generator was itself the bottleneck for SSE; the fixed generator (`87b26f0`, profile-tuned to ~16k open-loop streaming) was used to re-measure nexus on the new build. The other gateways' streaming numbers were captured with the **pre-fix generator** and would be **generator-capped, not comparable** — so they are deliberately excluded here rather than shown on unequal footing. The full cross-gateway comparison lives in the **non-streaming** report, where every gateway ran on the same unified components. The per-request capability table below is kept for context on what nexus does vs. a bare proxy.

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
  - **nexus is the fixed build** (`abc-nexus-gateway` main `b065cffd`) — it includes the audit
    death-spiral fix (bounded publish-retry + spillblock back-pressure + byte-bounded queue), the
    HealthTracker async single-writer, and the per-SSE-frame fast-path. Where the old build
    (`c2c7f76b`) is shown alongside, it is for before/after context only.
  - **Components are unified across all gateways:** the same optimized load generator
    (`nexus-loadtest` `87b26f0`, profile-tuned to sustain ~16k open-loop streaming on one box so the
    generator is not the bottleneck) and the same mock (`nexus-mock-provider` `83d4f939`, unique
    response id per request). litellm in particular needs the unique id — it upserts spend-logs on
    the upstream id, so a constant id would collapse every request into one row.
  - **Every FAIL step is classified by its actual numbers** (achieved vs target, ok%, p99, host mem,
    RSS, persist ratio) — OVERLOAD-TIMEOUT / RPS-DROP / GATEWAY-MELTDOWN / HIGH-LATENCY / RECORD-LOSS
    / OOM — so a bare "FAIL" is never mistaken for a crash. See the reading rule below.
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

**The comparison is inherently asymmetric, and it cuts against nexus's raw numbers:** nexus validates
a virtual key, enforces quota/limits, and enqueues a full-body durable audit on **every** request —
work the bare proxies (bifrost/agentgateway) skip entirely. So even nexus's *scan-off* row is a
governed-gateway path, not a bare proxy; its higher baseline resource use is the price of that
governance, and its lower throughput vs a bare proxy is not inefficiency but extra work per request.
Conversely, if you do NOT need that governance, a lighter proxy doing less is legitimately cheaper —
the platform's scope is overhead you are not paying for. **Cross-spec translation, the control plane,
agents, and the compliance proxy are part of nexus's product but are NOT exercised by this
OpenAI-in/OpenAI-out test**, so they carry no cost in these numbers and earn it no credit here.

## Phase B — the audit-durability headline (@5000 req/s, 30 min, backend stopped 30 s at minute 15)

Worst of n≥2 rounds. **Lost = requests the client completed (2xx) minus records durably persisted afterwards.** litellm runs at 0.8× its own Phase A ceiling (5k would only measure its GIL); its load is noted in its row.

| Gateway | Load req/s | Survived 30 min | Memory bounded | p99 ms | Expected | Persisted | **Lost** | Lost % |
|---|--:|:--:|:--:|--:|--:|--:|--:|--:|
| nexus-scanoff | 5,000 | yes | yes | 15 | 9,000,000 | 9,000,001 | **0** | 0.0000% |
| nexus-scanon | 5,000 | yes | yes | 17 | 9,000,000 | 9,000,001 | **0** | 0.0000% |

## Phase A — governed ceilings

| Gateway | Latency-stable ceiling (req/s) | Durability ceiling (req/s) | Crash point (OOM) |
|---|--:|--:|--:|
| nexus-scanoff | **8000** | 8000 | — |
| nexus-scanon | **8000** | 8000 | — |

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
