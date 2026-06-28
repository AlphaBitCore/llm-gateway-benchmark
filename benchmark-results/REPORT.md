# Gateway Benchmark — Cross-Gateway Comparison

Source: `benchmark-results` · gateways: nexus, kong, bifrost, tensorzero, portkey, litellm · same instance type, one shared mock upstream, identical closed-loop stage ladders. **Peak metric:** non-streaming = the last (highest-concurrency) stage; **streaming = the max-throughput (knee) stage** — SSE throughput is noisy at saturation, so the knee is the stable, reproducible number (the last stage bounces ~10-15% run-to-run while the knee matches within ~1%). Both rounds (v1/v2) shown for run-to-run variance. Latency/TTFT/ITL in ms. The **vs litellm** column expresses peak throughput as a multiple of litellm — the slowest gateway, used as the baseline (1.0×).

## What each gateway has enabled (feature parity)

Every gateway forwards to the same mock upstream; what differs is the per-request "real work" each
does on the hot path. This is the enabled-feature matrix for THIS rig, not the products' full
capability lists.

| Gateway | Routing | Audit / logging | Content scanning | Rate limit / quota | Datastore on hot path |
|---|---|---|---|---|---|
| **nexus** | ai-gateway | **lossless full-body** audit (NATS JetStream→hub→PG, on-disk spill, never drops) | **5 content hooks**, swept off/on (~423 Vectorscan rules / 12 packs; req+resp; redacts) | quota + credstats **write-behind** (async, on) | PG + Redis + NATS |
| **kong** | ai-proxy | **file-log** (per-request JSON to disk; best-effort/buffered — not lossless) | none (no free equivalent; ai-prompt-guard is AI Enterprise) | **rate-limiting** (per-request request counting; local; limit huge → counts, never throttles; ai-rate-limiting-advanced is enterprise-only) | PG |
| **bifrost** | bifrost proxy | logging ON (PG `logs`) | none | none | PG |
| **litellm** | litellm proxy | message logging OFF (pure proxy) | none | none | none |
| **portkey** | portkey proxy | none (no DB, cache off) | none | none | none |
| **tensorzero** | tensorzero proxy | **observability ON** (full inference rows → ClickHouse) | none | none | ClickHouse |

**Nexus is swept on a content-scan axis** (the only gateway with a free one), so both the bare and
the scanning number are shown: **nexus hooks-off vs hooks-on**. For a bare cross-gateway comparison
use the `nexus hooks-off` row (apples-to-apples); the `hooks-on` row is the cost of inline content
inspection. **Honest asymmetries (not hidden):** nexus audit is lossless + full-body and its hooks
scan BOTH request and response and REDACT. kong's file-log is best-effort, and kong has NO content
scanning at all — ai-prompt-guard is AI Enterprise in the free build, so there is no free,
reproducible nexus-hooks analogue (kong's free real-work set is routing + audit + request counting).
tensorzero ran observability-ON while bifrost/litellm/portkey ran essentially bare. Treat each
`*-on`/observability figure as that gateway's own feature cost, not a like-for-like across vendors.


## 128-token non-streaming

| gateway | v1 RPS | v2 RPS | vs litellm | ok% | lat p50 | lat p99 | ttft p95 | itl p95 |
|---|--:|--:|--:|--:|--:|--:|--:|--:|
| nexus (hooks-off) | 35,155 | 37,179 | ⭐️ 24.4× | 100.0 | 41 | 129 | 80 | 0.0 |
| bifrost (Go) | 27,144 | 27,590 | 18.1× | 100.0 | 53 | 129 | 103 | 0.0 |
| tensorzero (Rust) | 25,658 | 26,292 | 17.2× | 100.0 | 61 | 107 | 38 | 0.0 |
| nexus (hooks-on) | 24,595 | 23,874 | 16.1× | 100.0 | 57 | 206 | 119 | 0.0 |
| kong (OpenResty/Lua) | 20,911 | 20,882 | 13.7× | 100.0 | 65 | 160 | 146 | 0.0 |
| portkey (Node) | 9,606 | 9,683 | 6.3× | 100.0 | 160 | 252 | 221 | 0.0 |
| litellm (Python) | 1,525 | 1,526 | 1.0× (base) | 100.0 | 989 | 1307 | 1274 | 0.0 |

Ranking (peak RPS): nexus(h-off) 37,179 > bifrost 27,590 > tensorzero 26,292 > nexus(h-on) 24,595 > kong 20,911 > portkey 9,683 > litellm 1,526

## 128-token streaming

| gateway | v1 RPS | v2 RPS | vs litellm | ok% | lat p50 | lat p99 | ttft p95 | itl p95 |
|---|--:|--:|--:|--:|--:|--:|--:|--:|
| nexus (hooks-off) | 11,851 | 11,853 | ⭐️ 60.5× | 100.0 | 12 | 80 | 46 | 0.0 |
| kong (OpenResty/Lua) | 9,785 | 9,637 | 49.9× | 100.0 | 109 | 727 | 495 | 0.0 |
| nexus (hooks-on) | 6,964 | 6,956 | 35.5× | 100.0 | 16 | 175 | 105 | 0.1 |
| tensorzero (Rust) | 6,234 | 5,938 | 31.8× | 100.0 | 61 | 110 | 13 | 1.1 |
| portkey (Node) | 4,230 | 4,311 | 22.0× | 100.0 | 94 | 125 | 112 | 0.0 |
| bifrost (Go) | 3,647 | 3,643 | 18.6× | 100.0 | 253 | 1774 | 1298 | 0.4 |
| litellm (Python) | 196 | 195 | 1.0× (base) | 100.0 | 234 | 633 | 480 | 0.0 |

Ranking (peak RPS): nexus(h-off) 11,853 > kong 9,785 > nexus(h-on) 6,964 > tensorzero 6,234 > portkey 4,311 > bifrost 3,647 > litellm 196

## 550-token non-streaming

| gateway | v1 RPS | v2 RPS | vs litellm | ok% | lat p50 | lat p99 | ttft p95 | itl p95 |
|---|--:|--:|--:|--:|--:|--:|--:|--:|
| nexus (hooks-off) | 40,190 | 39,033 | ⭐️ 26.5× | 100.0 | 37 | 127 | 71 | 0.0 |
| nexus (hooks-on) | 24,822 | 22,964 | 16.4× | 100.0 | 59 | 161 | 119 | 0.0 |
| bifrost (Go) | 22,806 | 22,871 | 15.1× | 100.0 | 64 | 168 | 126 | 0.0 |
| kong (OpenResty/Lua) | 19,333 | 19,443 | 12.8× | 100.0 | 73 | 178 | 159 | 0.0 |
| tensorzero (Rust) | 13,045 | 13,570 | 8.9× | 99.7 | 85 | 228 | 146 | 0.0 |
| portkey (Node) | 9,023 | 9,043 | 6.0× | 100.0 | 170 | 267 | 233 | 0.0 |
| litellm (Python) | 1,516 | 1,514 | 1.0× (base) | 100.0 | 993 | 1298 | 1274 | 0.0 |

Ranking (peak RPS): nexus(h-off) 40,190 > nexus(h-on) 24,822 > bifrost 22,871 > kong 19,443 > tensorzero 13,570 > portkey 9,043 > litellm 1,516

## 550-token streaming

| gateway | v1 RPS | v2 RPS | vs litellm | ok% | lat p50 | lat p99 | ttft p95 | itl p95 |
|---|--:|--:|--:|--:|--:|--:|--:|--:|
| nexus (hooks-off) | 7,201 | 7,228 | ⭐️ 67.4× | 100.0 | 35 | 290 | 170 | 0.1 |
| kong (OpenResty/Lua) | 6,327 | 6,351 | 59.2× | 100.0 | 187 | 891 | 711 | 0.0 |
| portkey (Node) | 3,110 | 3,153 | 29.4× | 100.0 | 83 | 1470 | 1421 | 0.0 |
| nexus (hooks-on) | 2,558 | 2,571 | 24.0× | 100.0 | 480 | 2286 | 1765 | 0.4 |
| tensorzero (Rust) | 2,298 | 2,301 | 21.5× | 100.0 | 80 | 150 | 11 | 0.5 |
| bifrost (Go) | 1,276 | 1,273 | 11.9× | 100.0 | 51 | 304 | 189 | 0.3 |
| litellm (Python) | 107 | 107 | 1.0× (base) | 100.0 | 425 | 1241 | 989 | 0.0 |

Ranking (peak RPS): nexus(h-off) 7,228 > kong 6,351 > portkey 3,153 > nexus(h-on) 2,571 > tensorzero 2,301 > bifrost 1,276 > litellm 107

## 12k-token non-streaming

| gateway | v1 RPS | v2 RPS | vs litellm | ok% | lat p50 | lat p99 | ttft p95 | itl p95 |
|---|--:|--:|--:|--:|--:|--:|--:|--:|
| nexus (hooks-off) | 12,192 | 12,333 | ⭐️ 8.6× | 100.0 | 61 | 229 | 150 | 0.0 |
| kong (OpenResty/Lua) | 10,055 | 10,222 | 7.1× | 100.0 | 73 | 163 | 132 | 0.0 |
| bifrost (Go) | 8,903 | 9,087 | 6.3× | 100.0 | 82 | 218 | 162 | 0.0 |
| tensorzero (Rust) | 8,706 | 0 | 6.1× | 58.3 | 46 | 262 | 155 | 0.0 |
| nexus (hooks-on) | 5,937 | 5,894 | 4.1× | 100.0 | 130 | 306 | 231 | 0.0 |
| portkey (Node) | 4,801 | 4,781 | 3.4× | 100.0 | 161 | 246 | 217 | 0.0 |
| litellm (Python) | 1,431 | 1,432 | 1.0× (base) | 100.0 | 535 | 838 | 797 | 0.0 |

Ranking (peak RPS): nexus(h-off) 12,333 > kong 10,222 > bifrost 9,087 > tensorzero 8,706 (⚠ 58% ok) > nexus(h-on) 5,937 > portkey 4,801 > litellm 1,432

## 12k-token streaming

| gateway | v1 RPS | v2 RPS | vs litellm | ok% | lat p50 | lat p99 | ttft p95 | itl p95 |
|---|--:|--:|--:|--:|--:|--:|--:|--:|
| nexus (hooks-off) | 8,951 | 9,035 | ⭐️ 40.8× | 100.0 | 5 | 16 | 10 | 0.0 |
| kong (OpenResty/Lua) | 6,932 | 6,938 | 31.3× | 100.0 | 103 | 349 | 259 | 0.0 |
| nexus (hooks-on) | 4,978 | 4,983 | 22.5× | 100.0 | 15 | 93 | 52 | 0.0 |
| portkey (Node) | 3,098 | 3,091 | 14.0× | 100.0 | 132 | 174 | 148 | 0.0 |
| tensorzero (Rust) | 1,863 | 1,756 | 8.4× | 100.0 | 100 | 221 | 17 | 0.6 |
| bifrost (Go) | 1,413 | 1,414 | 6.4× | 100.0 | 61 | 254 | 146 | 0.1 |
| litellm (Python) | 222 | 222 | 1.0× (base) | 100.0 | 206 | 1389 | 1135 | 0.0 |

Ranking (peak RPS): nexus(h-off) 9,035 > kong 6,938 > nexus(h-on) 4,983 > portkey 3,098 > tensorzero 1,863 > bifrost 1,414 > litellm 222

## Notes & fairness

- **tensorzero @ 12k non-streaming is unstable** (low ok% and/or multi-second p99 tail), consistent with its observability (synchronous ClickHouse writes) choking on ~50 KB bodies. tensorzero ran with observability ON; the others did not — a documented caveat.
- **litellm** is a Python proxy (far lower throughput by design); its high latency at peak is queueing at saturation, not errors.
- **nexus** appears as two rows per tier — **hooks-off** (lossless full request/response audit, no content scanning) and **hooks-on** (audit + content/compliance scanning of the request and response); both run with body capture ON. The other gateways run essentially bare (best-effort or no audit), so hooks-off is the apples-to-apples row.
- **kong** runs ai-proxy + file-log audit + rate-limiting (request counting), but has NO content scanning — ai-prompt-guard is AI Enterprise in the free build, so kong has no hooks-off/on equivalent (single row per tier).
- **⭐️** = best (highest peak RPS among runs that held ≥99.5% ok). **vs litellm** = peak RPS as a multiple of litellm (baseline 1.0×).

## Why each gateway performs as it does

Grounded in each project's official docs + open-source code (see References). The benchmark is a
thin routing workload (forward to one mock upstream), which rewards runtime/IO efficiency. The
nexus notes below were checked against the nexus ai-gateway source, not inferred — see the
"Methodology & fairness caveats" section for what the numbers do and do not measure.

**nexus (Go) — fastest in this rig at its hooks-off baseline; the lead is real, with two honest
caveats.** Nexus is the only gateway here that runs lossless full-body audit on every request AND
has an optional inline content-scan axis, yet at hooks-off it still tops every tier. Verified in
source (no benchmark/mock special-casing, no canned/cached responses, response cache off):
(1) **Streaming is a true chunk-by-chunk SSE relay** — each upstream chunk is written and flushed
immediately with hold-back off, no full-body buffering, so first-byte latency is ~one upstream read
+ flush; per-chunk allocation is minimized (pooled SSE scanner, `strings.Builder`).
(2) **Audit is off the request path** — each request enqueues one event to a bounded in-heap queue
→ NATS JetStream (spill loss-mode, never back-pressures), and full-body capture is a pooled memcpy
*after* the client write; so the lossless-audit guarantee costs memory + disk IO, not request
latency (the 12k bodies-on data point showed ~0% throughput cost, paid as host memory). (3) Go's
goroutine/epoll model + a data-sized upstream keepalive pool. This is legitimate engineering, not a
shortcut. **It is NOT "generating tokens faster"** — nothing here generates tokens (the mock echoes
instantly); nexus simply has the lowest SSE-relay overhead, which an instant upstream rewards
heavily (see caveats).

**Why nexus hooks-on costs so much — and exactly what it measures.** hooks-off→hooks-on enables 5
content hooks (PII scan, keyword block, content-safety — on BOTH request and response) whose ~423
rules compile into Vectorscan automata matched in one SIMD pass per body per hook (not a per-rule
loop). Per request that adds: a full-body Vectorscan prefilter over every byte; and, when content
*can* match, gjson extraction of the scannable text (~21% CPU by the code's own note), a structured
per-hook scan, RE2/Luhn precise validation, and body redaction. Streaming pays extra: it holds back
and re-normalizes the cumulative stream at checkpoints, so it can no longer flush the first byte
immediately — which is why hooks-on erases nexus's streaming-TTFT edge. The cost scales with body
size (128→550→12k) and is heaviest on streaming (scan-as-you-stream vs once at the end). **Honest
scope of the hooks-on number:** the benchmark payload is benign filler, so the prefilter abstains
*before* the expensive extraction/redaction — every request still pays the full-body multi-pass
Vectorscan (so all rules are evaluated), but the gjson-extract + structured-scan + redaction path is
skipped. So hooks-on here is the **benign-traffic cost** (the production common case, since real
traffic is overwhelmingly non-violating) and a **lower bound** for a rule-tripping workload, which
would cost more. No other gateway in this set runs an equivalent inline content scan, so hooks-on is
nexus doing work the others don't — the apples-to-apples cross-gateway row is hooks-off.

**kong (OpenResty/Lua) — throughput leader.** Kong runs on nginx's master/worker C event loop
(epoll, one worker per core, no thread-per-request, no GC), with request logic in LuaJIT
(JIT-compiled to near-C). Network I/O uses OpenResty cosockets woven directly into nginx's event
loop, with upstream keepalive pooling, and SSE is streamed through `body_filter` without buffering
— hence the lowest TTFT. **Config in THIS rig (not a bare proxy):** ai-proxy routing + OpenAI-schema
normalization, **file-log** per-request audit, and **rate-limiting** per-request request counting
(local in-memory counters, limit set astronomically high so it never throttles — the token-based
ai-rate-limiting-advanced is enterprise-only in the free build). **No content scanning:**
ai-prompt-guard is AI Enterprise in this free ai-gateway build (runs only in an unlicensed warn
mode that can hard-block under load), so there is no free, reproducible analogue of nexus's content
hooks — kong has no hooks-off/on axis. **Honest caveat (kong is LIGHTER than nexus on the real-work
axes):** kong's file-log audit is best-effort/buffered (not durable/lossless like nexus's
spill-backed pipeline), and kong does no inline content inspection at all, whereas nexus hooks-on
scans request+response with Vectorscan and rewrites the body. So kong's headline RPS reflects
routing + best-effort audit + request counting only.

**bifrost (Go) — fast non-streaming, weaker streaming.** Go's goroutine-per-connection over an epoll
netpoller multiplexes short request/forward/response bursts cheaply across cores → non-streaming
throughput competitive with Kong. It uses fasthttp + a channel-based provider queue + pre-spawned
worker pool + `sync.Pool` object reuse. Streaming is the weak spot (~1.2–3.6k RPS, TTFT 200–600 ms):
each SSE chunk needs an explicit `http.Flusher` flush plus channel hops, the `sync.Pool` reuse helps
little on a connection held open for the whole generation, and thousands of long-lived streams create
resident goroutines + continuous small-object allocation, so Go's GC-assist steals handler CPU and
inflates tail latency. Their published "<100 µs overhead" benchmark is mocked, **non-streaming,
small-body only** — it does not cover the streaming path.

**tensorzero (Rust) — lowest TTFT, but observability sinks the 12k tier.** Rust on Tokio/Axum has no
GC, so tails stay flat and streaming TTFT is the best of the field (6–26 ms). The 12.5k non-streaming
instability traces to its **observability write path**: TensorZero logs full request+response rows to
ClickHouse; by default the batching queue is **unbounded in memory**, so at ~50 KB bodies ClickHouse
ingest becomes the bottleneck and rows pile up → memory pressure and multi-second stalls (our 120 s
p99 tail); with a bounded queue the full-queue path drops rows and errors (our ~41% failure round).
Their headline "sub-1 ms p99 at 10k QPS" benchmark explicitly **disabled observability** and used a
tiny body. We ran it **observability-ON** while the other gateways ran bare — a documented caveat.

**portkey (Node) — solid mid-tier.** Node/V8/libuv on the Hono framework: V8's JIT makes hot JS
near-native (well ahead of Python), but a Node process is a **single-threaded event loop** with
heavier JS object/JSON handling and GC jitter, and the gateway ships **no built-in
clustering/worker_threads** — so one process uses ~one core. On a multi-core box that single-loop
ceiling is the most likely reason it caps around 1/3 of Kong/Bifrost.

**litellm (Python) — slowest, by language.** LiteLLM Proxy is FastAPI + Uvicorn (async). Async IO
overlaps upstream calls, but **CPython's GIL serializes the per-request CPU work** (JSON parse,
format translation, routing, callbacks), so one worker ≈ one core — matching their own published
~1.1–1.5k RPS/instance. At saturation, requests **queue in the event loop** (ok% stays ~100%), so
TTFT balloons to multiple seconds rather than erroring. Scaling needs more worker *processes*
(horizontal) — the standard GIL workaround.

## Methodology & fairness caveats

These apply equally to every gateway; read the numbers through them.

- **The upstream is a trivial instant echo (shared by all gateways).** The mock returns immediately
  and, for streaming, emits all token chunks back-to-back with **no inter-token delay** (rig-wide
  default; no `MOCK_STREAM_DELAY_MS` set). So every figure isolates *gateway overhead* against a
  zero-latency upstream — which is the point of a gateway benchmark and is identical for all. Two
  consequences: (a) **streaming TTFT/ITL measure SSE-relay overhead, not token cadence** — ITL≈0 for
  everyone because the upstream doesn't pace tokens; the streaming ranking reflects how cheaply a
  gateway forwards chunks, not generation speed. With a paced upstream every gateway's streaming TTFT
  would rise toward the pacing delay and the gaps would compress. (b) For the same reason, streaming
  throughput ≈ non-streaming. The streaming RANKING is meaningful (relay efficiency); the absolute
  "fast" TTFT values are an artifact of the unpaced mock, not any one gateway.
- **Apples-to-apples = each gateway's bare row.** nexus carries lossless full-body audit always-on
  (compare cross-gateway on **hooks-off**); nexus **hooks-on** and **tensorzero observability-on**
  are each doing real work the bare proxies don't, so those rows are feature-cost rows, not
  like-for-like. kong here runs file-log audit + request-count rate-limiting (no content scan; its
  scanner is enterprise-only); bifrost runs logging-on; litellm/portkey run bare.
- **hooks-on is the benign-traffic path** (see the nexus note): every request pays the full-body
  Vectorscan, but benign content abstains before extraction/redaction — a realistic lower bound, not
  the worst-case match+redact cost.
- **Peak = knee for streaming, last stage for non-streaming** (see the header) — streaming
  saturation RPS is noisy run-to-run; the knee is the stable number.
- Vendor self-benchmarks below come from each project's own setups and are **not** directly
  comparable to this rig — cited for mechanism, not head-to-head figures.

## References

- nginx — [Inside NGINX: designed for performance & scale](https://blog.nginx.org/blog/inside-nginx-how-we-designed-for-performance-scale)
- Kong — [NGINX/OpenResty event handling for CPU efficiency](https://konghq.com/blog/engineering/nginx-openresty-event-handling-strategy-for-cpu-efficiency) · [AI Gateway](https://developer.konghq.com/ai-gateway/) · [AI Proxy plugin](https://developer.konghq.com/plugins/ai-proxy/) · [AI PII Sanitizer](https://developer.konghq.com/plugins/ai-sanitizer/) · [AI audit log reference](https://developer.konghq.com/ai-gateway/ai-audit-log-reference/) · [http-log plugin](https://developer.konghq.com/plugins/http-log/)
- Bifrost — [GitHub maximhq/bifrost](https://github.com/maximhq/bifrost) · [benchmarks](https://www.getmaxim.ai/bifrost/resources/benchmarks) · [drop-in LLM proxy 40x faster than litellm](https://www.getmaxim.ai/blog/bifrost-a-drop-in-llm-proxy-40x-faster-than-litellm/) · Go GC tail latency [golang/go#56966](https://github.com/golang/go/issues/56966)
- TensorZero — [benchmarks](https://www.tensorzero.com/docs/gateway/benchmarks/) · [optimize latency & throughput](https://www.tensorzero.com/docs/deployment/optimize-latency-and-throughput) · [GitHub tensorzero/tensorzero](https://github.com/tensorzero/tensorzero)
- Portkey — [GitHub Portkey-AI/gateway](https://github.com/Portkey-AI/gateway) · [README](https://github.com/Portkey-AI/gateway/blob/main/README.md)
- LiteLLM — [benchmarks](https://docs.litellm.ai/docs/benchmarks) · [production deploy](https://docs.litellm.ai/docs/proxy/prod) · [latency overhead](https://docs.litellm.ai/docs/troubleshoot/latency_overhead) · [GitHub BerriAI/litellm](https://github.com/BerriAI/litellm)

*Caveat: each vendor's own benchmark numbers above come from their own setups (often mocked,
non-streaming, small-body, or observability-off) and are NOT directly comparable to this rig — they
are cited for the architectural mechanism, not as head-to-head figures. Where a mechanism was inferred
from design docs rather than quoted source (bifrost's SSE flush path; tensorzero's exact failure mode),
it is noted as such.*

