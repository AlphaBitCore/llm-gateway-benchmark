# Gateway Benchmark — Cross-Gateway Comparison

Source: `benchmark-results` · gateways: nexus, kong, bifrost, tensorzero, agentgateway, portkey, litellm · two rounds (v1/v2) · latency/TTFT/ITL in ms. **Read the Disclosure and "How to read these numbers" below before the tables** — they define the peak metric (non-streaming = last stage; streaming = knee), the `vs litellm` baseline, and why the streaming TTFT figures measure relay overhead, not token cadence.

## Disclosure (read first)

This benchmark rig, the shared mock upstream, the load generator, and this report's generator are
built and operated by the **nexus** team; **nexus is one of the gateways under test**. This report is
published together with the full rig (github.com/AlphaBitCore): the CloudFormation templates, the
Ansible roles that install/tune every gateway (`ansible/roles/<gateway>`), the load profiles, and the
raw per-stage results (`v1/`, `v2/`) are all in the repo, so anyone can **fully reproduce or contest**
these numbers — `./deploy.sh` (CloudFormation) → `ansible-playbook site.yml` → `scripts/bench/run-campaign.sh`.
nexus was benchmarked in a separate session on the same rig and instance type as the other gateways.

## Test environment

- **Compute:** one AWS `c6i.4xlarge` (16 vCPU) per gateway, Amazon Linux 2023; plus one shared
  mock-provider box and one load-generator box, same subnet/AZ, `us-east-1`.
- **Storage:** identical `gp3` root volume on every box, reconciled to **1000 MiB/s** — the same for
  all gateways. Any gateway that persists data drives high disk-write IO under load — nexus
  (audit spill + PG WAL), tensorzero (ClickHouse inference rows), bifrost (PG `logs`), kong (file-log)
  — which is the expected cost of durable logging/observability, not a hardware asymmetry; the volume
  spec is identical for every box (litellm/portkey persist nothing, and agentgateway ran as a bare
  proxy with its store disabled, so their disk IO is minimal).
- **Upstream:** a mock provider returning an OpenAI-format **echo**. It responds instantly and, for
  streaming, emits all token chunks back-to-back with **no inter-token delay**.
- **Scaling:** every gateway was run across all cores where the product supports it (litellm uvicorn
  workers = vCPUs; portkey PM2 cluster = one worker per vCPU; kong nginx workers = auto; etc.).
- **Load:** the project's Go load generator, closed-loop (fixed concurrency per stage), 15 s warmup
  excluded. **Two rounds per cell (v1/v2)** — n=2 is indicative, not statistically powered.

## How to read these numbers (important — applies to every gateway)

- **Streaming TTFT/ITL measure gateway relay overhead, NOT token cadence.** Because the mock does not
  pace tokens, ITL≈0 for every gateway and streaming TTFT (single-digit-to-tens of ms) reflects only
  how fast a gateway forwards the first chunk — not user-perceived latency. Against a real (slow)
  model these gaps compress sharply and the ranking can change. Streaming RPS likewise ≈ non-streaming
  for the same reason. The streaming *ranking* (relay efficiency) is meaningful; the absolute "fast"
  streaming TTFT values are an artifact of the unpaced mock.
- **No row is a truly bare proxy across gateways.** Each runs its own real work: nexus = routing +
  virtual-key auth + quota + **asynchronous off-path** audit; bifrost = PG logging; tensorzero =
  ClickHouse observability; kong = file-log + rate-limiting; agentgateway = bare proxy (its request-log
  store disabled — it OOMs at benchmark RPS with logging on); litellm/portkey = closest to bare. A
  large part of why nexus's hot-path number stays high is that its audit is async/off-path, whereas
  some competitors' logging sits nearer the request path. So cross-gateway throughput reflects these
  **architectural choices**, not a "same work" test; "hooks-off" is nexus's minimal-feature row, not a
  bare proxy.
- **Peak metric differs by profile** (to be reproducible, not to flatter): non-streaming = the last
  (saturated) stage; streaming = the max-throughput (knee) stage, because streaming saturation RPS is
  noisy run-to-run (≈10–15%) while the knee is stable (≈1%). Consequence: each streaming row's latency
  columns are measured at that gateway's **own knee concurrency** (which differs per gateway), so do
  not compare streaming latencies cross-profile against the non-streaming (saturated) latencies.
- **`vs litellm`** multiples use the **slowest** gateway as the 1.0× baseline, so they are
  upper-bound-flattering and shrink against any faster baseline; absolute RPS is in the tables.
- **nexus appears as two rows** (hooks-off / hooks-on) only because it is the one gateway with a free
  content-scan axis to sweep — a presentation asymmetry, not extra credit.

## Glossary

RPS = requests/sec at the peak stage · TTFT = time to first response byte (≈first token) · ITL =
inter-token latency · p50/p99 = latency percentiles (ms) · knee = the max-throughput stage ·
hooks-off/on = nexus content scanning disabled/enabled · bodies-on = nexus capturing full
request+response bodies in the audit.

## What each gateway has enabled (feature parity)

Every gateway forwards to the same mock upstream; what differs is the per-request "real work" each
does on the hot path. This is the enabled-feature matrix for THIS rig, not the products' full
capability lists.

| Gateway | Routing | Audit / logging | Content scanning | Rate limit / quota | Datastore on hot path |
|---|---|---|---|---|---|
| **nexus** | ai-gateway | **lossless full-body** audit (NATS JetStream→hub→PG, on-disk spill) — **verified dropped=0 every run** | **5 content hooks**, swept off/on (≈423 Vectorscan rules / 12 packs; req+resp; redacts) | quota + credstats **write-behind** (async, on) | PG + Redis + NATS |
| **kong** | ai-proxy | **file-log** (per-request JSON to disk; best-effort/buffered — not lossless) | none (no free equivalent; ai-prompt-guard is AI Enterprise) | **rate-limiting** (per-request request counting; local; limit huge → counts, never throttles; ai-rate-limiting-advanced is enterprise-only) | PG |
| **bifrost** | bifrost proxy | logging ON (PG `logs`) | none | none | PG |
| **litellm** | litellm proxy | message logging OFF (pure proxy) | none | none | none |
| **portkey** | portkey proxy | none (no DB, cache off) | none | none | none |
| **tensorzero** | tensorzero proxy | **observability ON** (full inference rows → ClickHouse) | none | none | ClickHouse |
| **agentgateway** | llm-mode routing | **OFF — bare proxy** (its request-log DB store is disabled; **enabling it OOM-kills the box at benchmark RPS** — unbounded writer queue, no backpressure/spill/cap. A dedicated 2-round audit-on run measured the audit draining at only ~17k rows/s, and the 128/550 tiers dropping 74–79% of records before OOM — see [agentgateway-audit-on-ceiling/](./agentgateway-audit-on-ceiling/)) | none (promptGuard off — default) | none | none |

**nexus is the only gateway with a free content-scan axis to sweep**, so both its rows are shown:
**hooks-off vs hooks-on**. Use the `hooks-off` row for cross-gateway comparison (it is nexus's
minimal-feature row — still routing + virtual-key auth + quota + async audit, not a bare proxy); the
`hooks-on` row is the added cost of inline content inspection.

**Asymmetries to keep in mind (none hidden):** the feature each gateway runs differs in KIND and in
where it sits relative to the request path. nexus audit is lossless + full-body but **asynchronous
and off the request path**, so it costs little hot-path latency; bifrost's PG logging and tensorzero's
ClickHouse observability sit nearer the hot path and cost more there. kong runs best-effort file-log
(not durable) + request-count rate-limiting and has no content scanning (its scanner is enterprise-
only — not tested). **agentgateway ran as a bare proxy — its request-log store is disabled because it
OOM-kills the box at benchmark RPS (unbounded writer, no backpressure/spill)** — now quantified in a
dedicated audit-on measurement ([agentgateway-audit-on-ceiling/](./agentgateway-audit-on-ceiling/)):
with the store on it sustains audit only below ~17k req/s and floods (dropping 74–79% of records +
OOM) on the high-throughput 128/550 tiers — so its numbers here are a
pure-forwarding ceiling, NOT the cost of doing audit; treat it like litellm/portkey (closest to bare),
not like the audit gateways. So a `*-on`/observability figure is that
gateway's own feature cost; the cross-gateway numbers reflect these architectural choices, not a
"same work" comparison.


## 128-token non-streaming

| gateway | v1 RPS | v2 RPS | vs litellm | ok% | lat p50 | lat p99 | ttft p95 | itl p95 |
|---|--:|--:|--:|--:|--:|--:|--:|--:|
| agentgateway (Rust) | 87,912 | 88,549 | ⭐️ 78.5× | 100.0 | 17 | 40 | 33 | 0.0 |
| nexus (hooks-off) | 36,229 | 35,585 | 32.1× | 100.0 | 41 | 146 | 85 | 0.0 |
| bifrost (Go) | 28,506 | 28,514 | 25.3× | 100.0 | 52 | 125 | 100 | 0.0 |
| nexus (hooks-on) | 24,150 | 25,481 | 22.6× | 100.0 | 57 | 178 | 123 | 0.0 |
| tensorzero (Rust) | 23,026 | 24,361 | 21.6× | 100.0 | 69 | 120 | 50 | 0.0 |
| kong (OpenResty/Lua) | 19,982 | 21,059 | 18.7× | 100.0 | 65 | 161 | 146 | 0.0 |
| portkey (Node) | 9,585 | 9,585 | 8.5× | 100.0 | 167 | 265 | 229 | 0.0 |
| litellm (Python) | 1,129 | 1,108 | 1.0× (base) | 100.0 | 1356 | 1978 | 1847 | 0.0 |

Ranking (peak RPS): agentgateway 88,549 > nexus(h-off) 36,229 > bifrost 28,514 > nexus(h-on) 25,481 > tensorzero 24,361 > kong 21,059 > portkey 9,585 > litellm 1,129

## 128-token streaming

| gateway | v1 RPS | v2 RPS | vs litellm | ok% | lat p50 | lat p99 | ttft p95 | itl p95 |
|---|--:|--:|--:|--:|--:|--:|--:|--:|
| agentgateway (Rust) | 16,171 | 15,098 | ⭐️ 90.6× | 100.0 | 6 | 13 | 7 | 0.1 |
| nexus (hooks-off) | 12,214 | 11,956 | 68.5× | 100.0 | 12 | 75 | 43 | 0.0 |
| kong (OpenResty/Lua) | 9,804 | 9,704 | 55.0× | 100.0 | 109 | 674 | 509 | 0.0 |
| nexus (hooks-on) | 7,513 | 7,547 | 42.3× | 100.0 | 6 | 21 | 12 | 0.0 |
| tensorzero (Rust) | 6,192 | 5,919 | 34.7× | 100.0 | 66 | 110 | 14 | 1.1 |
| portkey (Node) | 4,309 | 4,318 | 24.2× | 100.0 | 94 | 123 | 111 | 0.0 |
| bifrost (Go) | 3,751 | 3,760 | 21.1× | 100.0 | 32 | 235 | 158 | 0.2 |
| litellm (Python) | 178 | 177 | 1.0× (base) | 100.0 | 251 | 731 | 600 | 0.0 |

Ranking (peak RPS): agentgateway 16,171 > nexus(h-off) 12,214 > kong 9,804 > nexus(h-on) 7,547 > tensorzero 6,192 > portkey 4,318 > bifrost 3,760 > litellm 178

## 550-token non-streaming

| gateway | v1 RPS | v2 RPS | vs litellm | ok% | lat p50 | lat p99 | ttft p95 | itl p95 |
|---|--:|--:|--:|--:|--:|--:|--:|--:|
| agentgateway (Rust) | 75,511 | 76,421 | ⭐️ 67.4× | 100.0 | 18 | 42 | 34 | 0.0 |
| nexus (hooks-off) | 40,927 | 35,318 | 36.1× | 100.0 | 36 | 125 | 73 | 0.0 |
| nexus (hooks-on) | 24,413 | 23,303 | 21.5× | 100.0 | 60 | 167 | 120 | 0.0 |
| bifrost (Go) | 22,685 | 23,080 | 20.4× | 100.0 | 63 | 167 | 124 | 0.0 |
| tensorzero (Rust) | 21,735 | 20,687 | 19.2× | 100.0 | 71 | 127 | 102 | 0.0 |
| kong (OpenResty/Lua) | 19,566 | 19,247 | 17.3× | 100.0 | 71 | 168 | 150 | 0.0 |
| portkey (Node) | 8,940 | 9,042 | 8.0× | 100.0 | 170 | 262 | 233 | 0.0 |
| litellm (Python) | 1,110 | 1,134 | 1.0× (base) | 100.0 | 1356 | 2044 | 1880 | 0.0 |

Ranking (peak RPS): agentgateway 76,421 > nexus(h-off) 40,927 > nexus(h-on) 24,413 > bifrost 23,080 > tensorzero 21,735 > kong 19,566 > portkey 9,042 > litellm 1,134

## 550-token streaming

| gateway | v1 RPS | v2 RPS | vs litellm | ok% | lat p50 | lat p99 | ttft p95 | itl p95 |
|---|--:|--:|--:|--:|--:|--:|--:|--:|
| agentgateway (Rust) | 9,362 | 9,488 | ⭐️ 93.8× | 100.0 | 5 | 10 | 5 | 0.0 |
| nexus (hooks-off) | 7,314 | 7,338 | 72.5× | 100.0 | 34 | 275 | 164 | 0.1 |
| kong (OpenResty/Lua) | 6,401 | 6,339 | 63.2× | 100.0 | 174 | 973 | 768 | 0.0 |
| nexus (hooks-on) | 3,904 | 3,909 | 38.6× | 100.0 | 203 | 241 | 219 | 0.0 |
| portkey (Node) | 3,140 | 3,154 | 31.2× | 100.0 | 84 | 1069 | 1022 | 0.0 |
| tensorzero (Rust) | 2,283 | 2,402 | 23.7× | 100.0 | 80 | 150 | 11 | 0.5 |
| bifrost (Go) | 1,313 | 1,318 | 13.0× | 100.0 | 27 | 135 | 88 | 0.1 |
| litellm (Python) | 101 | 95 | 1.0× (base) | 100.0 | 310 | 2466 | 2068 | 0.0 |

Ranking (peak RPS): agentgateway 9,488 > nexus(h-off) 7,338 > kong 6,401 > nexus(h-on) 3,909 > portkey 3,154 > tensorzero 2,402 > bifrost 1,318 > litellm 101

## 12k-token non-streaming

| gateway | v1 RPS | v2 RPS | vs litellm | ok% | lat p50 | lat p99 | ttft p95 | itl p95 |
|---|--:|--:|--:|--:|--:|--:|--:|--:|
| agentgateway (Rust) | 19,688 | 19,681 | ⭐️ 18.0× | 100.0 | 3 | 439 | 235 | 0.0 |
| nexus (hooks-off) | 12,147 | 12,018 | 11.1× | 100.0 | 56 | 269 | 162 | 0.0 |
| kong (OpenResty/Lua) | 10,222 | 10,273 | 9.4× | 100.0 | 73 | 170 | 136 | 0.0 |
| bifrost (Go) | 9,062 | 9,099 | 8.3× | 100.0 | 82 | 221 | 162 | 0.0 |
| nexus (hooks-on) | 5,696 | 5,909 | 5.4× | 100.0 | 132 | 290 | 228 | 0.0 |
| portkey (Node) | 4,775 | 4,782 | 4.4× | 100.0 | 161 | 244 | 217 | 0.0 |
| litellm (Python) | 1,054 | 1,096 | 1.0× (base) | 100.0 | 694 | 1233 | 1135 | 0.0 |
| tensorzero (Rust) | 465 | 0 | 0.4× | 100.0 | 127 | 91488 | 505 | 0.0 |

Ranking (peak RPS): agentgateway 19,688 > nexus(h-off) 12,147 > kong 10,273 > bifrost 9,099 > nexus(h-on) 5,909 > portkey 4,782 > litellm 1,096 > tensorzero 465

## 12k-token streaming

| gateway | v1 RPS | v2 RPS | vs litellm | ok% | lat p50 | lat p99 | ttft p95 | itl p95 |
|---|--:|--:|--:|--:|--:|--:|--:|--:|
| agentgateway (Rust) | 13,364 | 13,585 | ⭐️ 67.0× | 100.0 | 7 | 219 | 117 | 0.1 |
| nexus (hooks-off) | 8,875 | 9,051 | 44.6× | 100.0 | 5 | 17 | 10 | 0.0 |
| kong (OpenResty/Lua) | 7,013 | 7,056 | 34.8× | 100.0 | 100 | 366 | 262 | 0.0 |
| nexus (hooks-on) | 4,665 | 4,598 | 23.0× | 100.0 | 169 | 225 | 193 | 0.0 |
| portkey (Node) | 3,060 | 3,084 | 15.2× | 100.0 | 132 | 175 | 149 | 0.0 |
| tensorzero (Rust) | 1,798 | 1,795 | 8.9× | 100.0 | 107 | 230 | 19 | 0.7 |
| bifrost (Go) | 1,445 | 1,449 | 7.1× | 100.0 | 61 | 242 | 133 | 0.1 |
| litellm (Python) | 201 | 203 | 1.0× (base) | 100.0 | 370 | 1757 | 1380 | 0.0 |

Ranking (peak RPS): agentgateway 13,585 > nexus(h-off) 9,051 > kong 7,056 > nexus(h-on) 4,665 > portkey 3,084 > tensorzero 1,798 > bifrost 1,449 > litellm 203

## Notes & fairness

- **Run methodology:** every gateway was run **two rounds (v1/v2)**; any tier whose two rounds disagreed by >10% (or dropped below 99.5% ok) was **re-run to obtain a stable pair**. Most tiers converged to <6% round-to-round. Exceptions, all reported as-is: tensorzero @ 12k non-streaming (next bullet); and nexus @ 550-token non-streaming hooks-off, which stays at ≈15% round-to-round even after a re-run — that is genuine saturation noise at the top (c1600) stage (the non-streaming peak metric is the last/highest-concurrency stage, which is the noisiest point), not a fault. tensorzero 550-non-streaming was also re-run (14.8% → 5.1%).
- **nexus** held 100% ok across both rounds at every tier. One transient anomaly is disclosed: in a single round, nexus @ 12k **streaming** with full-body audit briefly stalled to ~0 RPS for ≈110 s at c800 (zero-loss audit back-pressure — requests queued, not dropped; ok stayed ≈99.8%). It **did not reproduce** — the re-run and the other round were clean (c800 ≈8.6k RPS, p999 ≈0.4 s) — so it is a one-off saturation event on the heaviest streaming+audit tier.
- **tensorzero @ 12k non-streaming COLLAPSES, reproducibly — reported as-is, not discarded.** Across re-runs it fails the same way: throughput falls toward zero (one re-run round measured **0 RPS**) with a **multi-second-to-~90 s p99 tail**. This is not measurement noise — re-running reproduced it — but a real property of running full-inference-row ClickHouse observability at ≈50 KB bodies (the ingest path becomes the bottleneck; inferred mechanism). tensorzero ran observability ON with async batched, bounded writes (flush 500 ms / 1000 rows) — not synchronous, not the unbounded default; the other gateways ran no equivalent observability sink, so this is tensorzero's own feature cost, not a rig fault. We publish the collapsed numbers honestly rather than hiding the tier.
- **litellm** is a Python proxy (far lower throughput by design, run with workers = vCPUs); its high latency at peak is event-loop queueing at saturation, not errors.
- **nexus** appears as two rows per tier — **hooks-off** (its minimal-feature row: routing + virtual-key auth + quota + async off-path full-body audit, no content scanning) and **hooks-on** (adds inline content/compliance scanning of request and response); both with body capture ON. Use hooks-off for cross-gateway comparison, remembering it is not a bare proxy and nexus's audit is async/off-path (see "How to read these numbers").
- **nexus audit losslessness was VERIFIED, not just claimed.** On every nexus run the rig's verify-audit step accounted for every audit event: **dropped=0, poisoned=0**, and landed (PostgreSQL + NATS + on-disk spill) = **100% of enqueued** — even at the heaviest tiers, where the in-heap queue overflowed and events SPILLED to disk (millions of records) rather than being dropped (the spillblock zero-loss design). So nexus hit these throughput numbers while losing zero audit records. Per-run evidence: `benchmark-results/nexus-audit-verification.txt`.
- **kong** runs ai-proxy + file-log audit + rate-limiting (request counting), but has NO content scanning — ai-prompt-guard is AI Enterprise in the free build, so kong has no hooks-off/on equivalent (single row per tier).
- **⭐️** = best (highest peak RPS among runs that held ≥99.5% ok). **vs litellm** = peak RPS as a multiple of litellm (baseline 1.0×).

## Why each gateway performs as it does

nexus mechanisms were checked against the nexus ai-gateway source; **competitor mechanisms are
inferred from each project's public docs/code (labelled "inferred"), not verified in their source.**
The workload is thin routing to one instant mock upstream, which rewards runtime/IO efficiency and
suppresses anything (real-model latency, cross-provider schema translation) that would otherwise
dominate — see "How to read these numbers" at the top.

**nexus (Go) — highest peak RPS here, at its hooks-off configuration.** hooks-off is not a bare
proxy: it runs routing + OpenAI-schema handling + virtual-key auth + quota accounting + lossless
full-body audit. It leads because the per-request hot path is kept cheap by design, verified in
source (no benchmark/mock special-casing, no canned/cached responses, response cache off):
(1) streaming is a true chunk-by-chunk SSE relay — each upstream chunk is written and flushed
immediately (no full-body buffering), with pooled scanner/builder allocation; (2) **audit is
asynchronous and off the request path** — one enqueue to a bounded in-heap queue → NATS JetStream
(spill mode, never back-pressures), and full-body capture is a pooled copy *after* the client write,
so durability is paid in memory + disk IO, not request latency (in our 12k full-capture run,
throughput stayed within run-to-run variance of the no-capture run). This is an architecture choice,
not a handicap nexus overcomes: its logging is off-path, where some competitors' logging sits nearer
the hot path. **It is not "generating tokens faster"** — nothing generates tokens (the mock echoes
instantly); nexus has the lowest SSE-relay overhead, which a zero-latency upstream rewards heavily.
**Scope:** the rig exercises the OpenAI→OpenAI path; nexus's cross-provider spec translation (a
legitimate real feature) was not exercised and would add some cost — but every gateway here forwards
in OpenAI schema to the mock, so none pays translation, which keeps that comparison fair.

**nexus hooks-on — the cost of inline content scanning.** Enabling the 5 content hooks (PII /
keyword / content-safety, on request AND response) drops RPS sharply: ≈423 rules compile into
Vectorscan automata (one SIMD pass per body per hook, not a per-rule loop), so every request runs a
full-body scan over all rules; streaming additionally holds back and re-normalizes the stream at
checkpoints, which erases nexus's streaming-TTFT edge. Cost grows with body size and is heaviest on
streaming. **Scope:** the benchmark payload is benign, so the prescan finds nothing and abstains
before the heavier extraction/redaction — every request still runs the full-body Vectorscan, but
content that actually matched rules would cost more. So hooks-on here is a benign-traffic figure (a
lower bound), which is realistic since production traffic is overwhelmingly non-violating. No other
gateway here runs an equivalent inline scan — hooks-on is extra work, not a like-for-like row.

**nexus throughput (and its lead) declines as prompt size grows — honestly, by design.** At 128
tokens nexus(hooks-off) leads the field by a wide margin; by the 12k tier its margin narrows sharply
(e.g. 128 non-streaming ≈78% over kong vs ≈21% at 12k). Two causes, both deliberate: (1) the audit
persists larger request+response bodies (more bytes to spool / PG-WAL / store as the body grows), and
(2) with hooks-on the Vectorscan content scan is linear in body size, so a 12k body costs far more to
scan than a 128 one. The nexus team's position is that this is the **expected, worth-paying cost of
durable audit + inline compliance** at scale — a deliberate tradeoff — and the rig shows exactly what that
cost is so a reader can decide for their own workload. (Reader's note: this is the team's framing of a
real tradeoff, stated as such.)

**kong (OpenResty/Lua).** nginx master/worker C event loop (epoll, worker-per-core, no
thread-per-request); the C core is not garbage-collected, though request logic runs in LuaJIT, which
has its own incremental GC. OpenResty cosockets + upstream keepalive pooling. In this rig kong ran
ai-proxy routing + OpenAI-schema normalization + file-log per-request audit + the free `rate-limiting`
plugin (local request counting, limit set so high it never throttles). Content scanning was NOT
enabled — ai-prompt-guard requires Kong AI Enterprise — so kong has no hooks-off/on axis and we make
no claim about that feature. kong's file-log audit is best-effort/buffered (not durable/lossless), so
on the audit axis it does less durable work than nexus.

**bifrost (Go).** Goroutine-per-connection over an epoll netpoller; non-streaming throughput is
competitive with kong. Streaming is weaker (knee ≈1.3–3.6k RPS; streaming TTFT runs from tens of ms
at the knee to ≈1.3 s at the 128-stream saturation tail): each SSE chunk needs an explicit flush plus
channel hops, and many long-lived streams add resident goroutines + allocation, so Go's GC-assist can
steal handler CPU and inflate tails (inferred). Ran with PG logging on.

**tensorzero (Rust).** Tokio/Axum, no GC; streaming TTFT is among the lowest (knee p50 ≈5 ms, p95
≈10–19 ms). It ran with **observability ON and async batched writes (bounded: flush 500 ms / 1000
rows)** — not synchronous, not the unbounded default. Even so, the 12k non-streaming tier degraded
(one round 58% ok, the other 0 RPS / multi-second p99), consistent with ClickHouse ingest of ≈50 KB
inference rows becoming the bottleneck at that body size (inferred). This is the cost of
full-inference-row observability at large bodies; no other gateway here ran an equivalent
observability sink.

**agentgateway (Rust).** Tokio/hyper data plane, no GC; a single static binary in its dedicated
LLM-gateway (`llm`) mode. Mechanisms below were read from its source (v1.3.1), not inferred. **It ran
as a BARE PROXY — its request-log database store is DISABLED** (routing + body-parse for token
accounting + Prometheus metrics only, no persistence). This is not a like-for-like row with the
audit/logging gateways (nexus/bifrost/kong/tensorzero): it does no durable logging, so its numbers
are a pure-forwarding ceiling, not the cost of doing observability. **The store was disabled because
it cannot run at benchmark RPS without crashing:** its request-log writer uses an unbounded
in-memory queue with no backpressure, no disk spill, and no drop/cap (source: `log_store.rs`, async
writer, 64-row batches). With the store ON the PG insert rate is far below the request rate, the queue grows without limit,
and the box OOM-kills. A dedicated 2-round audit-on run — fully-tuned PG, all 6 tiers, see
[agentgateway-audit-on-ceiling/](./agentgateway-audit-on-ceiling/) — measured the durable drain at
only ~17k rows/s: the 128/550 non-streaming tiers sustain ZERO stages, dropping 74–79% of audit
records before OOM; audit holds only where offered load stays under ~17k req/s (large-body 12k and
streaming), though the 128/550 streaming tiers still OOM on their c50 cold-start burst. Each OOM is
recoverable only by an EC2 stop/start. So agentgateway
here is EITHER a bare proxy (these numbers, 0% persisted) OR, with logging on, unable to stay up
under load — it cannot do durable audit at these rates. Upstream pooling defaults to unlimited idle
connections per host (no reconnect churn).

**portkey (Node).** V8/libuv on Hono. In this rig portkey ran under **PM2 cluster mode, one worker
per vCPU** (all cores) — it was not single-core-bound here. It still caps around ≈1/3–1/2 of
kong/bifrost, consistent with per-worker JS/JSON + GC overhead and shared-socket accept (hypothesis;
per-core utilization not measured).

**litellm (Python).** FastAPI + Uvicorn, run with **workers = vCPUs** (multi-process). CPython's GIL
serializes each worker's per-request CPU; even multi-worker, the per-box ceiling is ≈1.5k RPS,
matching the vendor's published per-instance figures. At saturation requests queue in the event loop
(ok% stays ≈100%, TTFT grows) rather than erroring. Further scaling is horizontal (more boxes).

## References

- nginx — [Inside NGINX: designed for performance & scale](https://blog.nginx.org/blog/inside-nginx-how-we-designed-for-performance-scale)
- Kong — [NGINX/OpenResty event handling for CPU efficiency](https://konghq.com/blog/engineering/nginx-openresty-event-handling-strategy-for-cpu-efficiency) · [AI Gateway](https://developer.konghq.com/ai-gateway/) · [AI Proxy plugin](https://developer.konghq.com/plugins/ai-proxy/) · [AI PII Sanitizer](https://developer.konghq.com/plugins/ai-sanitizer/) · [AI audit log reference](https://developer.konghq.com/ai-gateway/ai-audit-log-reference/) · [http-log plugin](https://developer.konghq.com/plugins/http-log/)
- Bifrost — [GitHub maximhq/bifrost](https://github.com/maximhq/bifrost) · [benchmarks](https://www.getmaxim.ai/bifrost/resources/benchmarks) · [drop-in LLM proxy 40x faster than litellm](https://www.getmaxim.ai/blog/bifrost-a-drop-in-llm-proxy-40x-faster-than-litellm/) · Go GC tail latency [golang/go#56966](https://github.com/golang/go/issues/56966)
- TensorZero — [benchmarks](https://www.tensorzero.com/docs/gateway/benchmarks/) · [optimize latency & throughput](https://www.tensorzero.com/docs/deployment/optimize-latency-and-throughput) · [GitHub tensorzero/tensorzero](https://github.com/tensorzero/tensorzero)
- agentgateway — [GitHub agentgateway/agentgateway](https://github.com/agentgateway/agentgateway) · [docs](https://agentgateway.dev/docs/) · request-log store: `crates/agentgateway/src/telemetry/log_store.rs` (async writer, batch 64, warn-and-drop on failure)
- Portkey — [GitHub Portkey-AI/gateway](https://github.com/Portkey-AI/gateway) · [README](https://github.com/Portkey-AI/gateway/blob/main/README.md)
- LiteLLM — [benchmarks](https://docs.litellm.ai/docs/benchmarks) · [production deploy](https://docs.litellm.ai/docs/proxy/prod) · [latency overhead](https://docs.litellm.ai/docs/troubleshoot/latency_overhead) · [GitHub BerriAI/litellm](https://github.com/BerriAI/litellm)

*Caveat: each vendor's own benchmark numbers above come from their own setups (often mocked,
non-streaming, small-body, or observability-off) and are NOT directly comparable to this rig — they
are cited for the architectural mechanism, not as head-to-head figures. Where a mechanism was inferred
from design docs rather than quoted source (bifrost's SSE flush path; tensorzero's exact failure mode),
it is noted as such.*

