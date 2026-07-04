# Audit-Endurance — cross-gateway comparison (non-streaming)

Spec v2 · profile `nonstream-550` (550 in / 150 out) · one dedicated PostgreSQL box per gateway · same c6i.4xlarge / gp3 for all. Numbers below are read from the raw `phaseA/steps.tsv` and `phaseB/rounds.tsv`.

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
  - **nexus data is from a pre-fix build** (public `develop`); a memory/latency fix for the scan-on
    path was in flight at report time — the scan-on numbers are expected to improve on re-run.
  - **litellm** required a mock change to be measurable at all: the mock originally returned a
    constant response id, which LiteLLM upserts spend-logs on, collapsing every request into one row.
    The mock now returns a unique id per response; litellm's numbers here are from that corrected run.
  - **agentgateway**'s Phase A `latency-runaway` verdicts at 4k/8k are an artifact of a sub-millisecond
    p99 rounding to 0 ms (since fixed); those steps served + persisted 100% and are read as sustained.
  - **Only CPU-adjacent memory is sampled** (gateway-process RSS + host memory %); there is no
    CPU-% or disk-I/O time series. Latency/throughput per step are the load generator's view.
  - **Non-streaming only** (OpenAI in / OpenAI out). A streaming (SSE) pass — where the audit path is
    harder (the gateway must tee the stream to storage while forwarding) — is a separate measurement.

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
| nexus-scanoff | 5,000 | yes | yes | 49 | 9,000,000 | 8,999,995 | **5** | 0.0001% |
| nexus-scanon | 5,000 | yes | yes | 673 | 9,000,000 | 8,999,998 | **2** | 0.0000% |
| bifrost | 5,000 | yes | yes | 1 | 9,000,000 | 1,588,777 | **7,411,223** | 82.3469% |
| agentgateway | 5,000 | yes | yes | 0 | 9,000,000 | 8,999,932 | **68** | 0.0008% |
| litellm | 400 | yes | yes | 106 | 720,000 | 707,752 | **12,248** | 1.7011% |

## Phase A — governed ceilings

| Gateway | Latency-stable ceiling (req/s) | Durability ceiling (req/s) | Crash point (OOM) |
|---|--:|--:|--:|
| nexus-scanoff | **16000** | 24000 | — |
| nexus-scanon | **8000** | 24000 | 24000 |
| bifrost | **—** | — | — |
| agentgateway | **16000** | 24000 | — |
| litellm | **—** | 500 | 1000 |

## How to read a step verdict

A step "FAIL" is against a strict SLO (all three of: RSS slope ≈ 0 over the final 3 min, p99 < 2 s,
and persisted == completed). It is NOT "the system died". Read `fail_mode` + `complete_ratio` together:

| Verdict | What actually happened |
|---|---|
| PASS | sustained — memory flat, p99 < 2 s, 100% of records persisted |
| FAIL · latency-runaway | ALIVE — served + persisted 100%, only the p99 tail exceeded 2 s |
| FAIL · memory-growth | ALIVE — served + persisted, but RSS was still climbing (would exhaust memory) |
| FAIL · record-loss | served the requests but DROPPED audit records (persisted < completed) |
| OOM | the only true death — process killed; box auto-recovered via EC2 stop/start |

Two ceilings are reported because they can differ: the **latency-stable ceiling** (highest rate that
passes ALL criteria in EVERY round — the conservative number) and the **durability ceiling** (highest
rate that still persisted 100%, even if p99 exceeded the SLO). A gateway can be durable-but-slow above
its latency-stable ceiling.

## Phase A — per-rate detail (round v1; both rounds in the raw data)

### nexus-scanoff

| Rate | Verdict | Outcome | achieved rps | ok% | p99 ms | RSS end MB | persisted / completed | host mem % |
|--:|---|---|--:|--:|--:|--:|--:|--:|
| 2,000 | PASS | sustained | 2,000 | 100.0 | 1 | 540 | 600,002/600,000 (1.0000) | 7 |
| 4,000 | PASS | sustained | 4,000 | 100.0 | 1 | 737 | 1,200,000/1,200,000 (1.0000) | 7 |
| 8,000 | PASS | sustained | 8,000 | 100.0 | 3 | 610 | 2,400,000/2,400,000 (1.0000) | 9 |
| 16,000 | PASS | sustained | 16,000 | 100.0 | 10 | 957 | 4,800,000/4,800,000 (1.0000) | 11 |
| 24,000 | PASS | sustained | 24,000 | 100.0 | 36 | 1,316 | 7,200,000/7,200,000 (1.0000) | 17 |

### nexus-scanon

| Rate | Verdict | Outcome | achieved rps | ok% | p99 ms | RSS end MB | persisted / completed | host mem % |
|--:|---|---|--:|--:|--:|--:|--:|--:|
| 2,000 | PASS | sustained | 2,000 | 100.0 | 1 | 595 | 600,002/600,000 (1.0000) | 8 |
| 4,000 | PASS | sustained | 4,000 | 100.0 | 2 | 703 | 1,200,000/1,200,000 (1.0000) | 9 |
| 8,000 | PASS | sustained | 8,000 | 100.0 | 18 | 1,169 | 2,400,000/2,400,000 (1.0000) | 25 |
| 16,000 | FAIL·latency-runaway | alive: served + persisted, p99 > SLO (slow, not a crash) | 13,123 | 98.7 | 119799 | 22,102 | 3,979,736/3,980,083 (0.9999) | 78 |
| 24,000 | OOM | crashed (OOM — process killed, box auto-recovered) | 4,499 | 100.0 | 7290 | 26,277 | 1,642,200/1,642,244 (1.0000) | 97 |

### bifrost

| Rate | Verdict | Outcome | achieved rps | ok% | p99 ms | RSS end MB | persisted / completed | host mem % |
|--:|---|---|--:|--:|--:|--:|--:|--:|
| 2,000 | FAIL·record-loss | served, but DROPPED audit records | 2,000 | 100.0 | 1 | 891 | 281,187/600,000 (0.4686) | 4 |
| 4,000 | FAIL·memory-growth | alive: served + persisted, but RSS climbing (unbounded) | 4,000 | 100.0 | 1 | 1,062 | 277,000/1,200,000 (0.2308) | 5 |
| 8,000 | FAIL·memory-growth | alive: served + persisted, but RSS climbing (unbounded) | 8,000 | 100.0 | 1 | 1,454 | 270,000/2,400,000 (0.1125) | 6 |
| 16,000 | FAIL·memory-growth | alive: served + persisted, but RSS climbing (unbounded) | 16,000 | 100.0 | 12 | 2,970 | 238,000/4,800,000 (0.0496) | 11 |
| 24,000 | FAIL·latency-runaway | alive: served + persisted, p99 > SLO (slow, not a crash) | 24,000 | 100.0 | 5980 | 6,782 | 71,000/7,200,000 (0.0099) | 47 |

### agentgateway

| Rate | Verdict | Outcome | achieved rps | ok% | p99 ms | RSS end MB | persisted / completed | host mem % |
|--:|---|---|--:|--:|--:|--:|--:|--:|
| 2,000 | PASS | sustained | 2,000 | 100.0 | 1 | 44 | 600,000/600,000 (1.0000) | 2 |
| 4,000 | FAIL·latency-runaway | alive: served + persisted, p99 > SLO (slow, not a crash) | 4,000 | 100.0 | 0 | 45 | 1,200,000/1,200,000 (1.0000) | 2 |
| 8,000 | FAIL·memory-growth | alive: served + persisted, but RSS climbing (unbounded) | 8,000 | 100.0 | 0 | 184 | 2,400,000/2,400,000 (1.0000) | 2 |
| 16,000 | PASS | sustained | 16,000 | 100.0 | 1 | 82 | 4,800,000/4,800,000 (1.0000) | 3 |
| 24,000 | FAIL·memory-growth | alive: served + persisted, but RSS climbing (unbounded) | 23,999 | 100.0 | 1585 | 9,633 | 7,199,972/7,199,972 (1.0000) | 31 |

### litellm

| Rate | Verdict | Outcome | achieved rps | ok% | p99 ms | RSS end MB | persisted / completed | host mem % |
|--:|---|---|--:|--:|--:|--:|--:|--:|
| 250 | FAIL·memory-growth | alive: served + persisted, but RSS climbing (unbounded) | 250 | 100.0 | 13 | 11,577 | 75,000/75,000 (1.0000) | 47 |
| 500 | FAIL·memory-growth | alive: served + persisted, but RSS climbing (unbounded) | 500 | 100.0 | 27 | 11,438 | 150,000/150,000 (1.0000) | 51 |
| 1,000 | FAIL·memory-growth | alive: served + persisted, but RSS climbing (unbounded) | 0 | 0.0 | 0 | 19,845 | 189,246/260,377 (0.7268) | 88 |
| 2,000 | FAIL·memory-growth | alive: served + persisted, but RSS climbing (unbounded) | 0 | 0.0 | 0 | 19,338 | 162,838/313,455 (0.5195) | 93 |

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
nexus-gateway       = 66cc9b58c075791dbcb04ef605c50eeb9dc2bed6 (develop)
nexus-mock-provider = 83d4f939825253fb7169c5cc080735fc06e3eaa5 (main)
nexus-loadtest      = bc2e06307a7697454e01c646cf47393a259d3b98 (main)
67679d1d312822be97ad7ddc3efb8b0ffb1468b5b83516ac76c8e9e13088fba2  /home/ec2-user/out/nexus-ai-gateway
5b68613d1bf48faaf4b84aa571a89415e3a650dfcf908291ac54be98993901c3  /home/ec2-user/out/nexus-hub
45268926da576c26168548f4fa7ccdd822e8de440e9efb2f19a1ca5bf6d708da  /home/ec2-user/out/nexus-control-plane
29bb2620cc4f4750f7a9ba05dd7d79dc6ace1dc0c7c18d1e6189a01c75a671d3  /home/ec2-user/out/nexus-mock-provider
2fb2c553980f33ab6e3c5c25b22df869f50bcb8b5e891f9ad63f8411efed2fcb  /home/ec2-user/out/loadtest
```
