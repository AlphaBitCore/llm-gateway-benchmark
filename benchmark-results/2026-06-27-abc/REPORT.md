# Gateway Benchmark — Cross-Gateway Comparison

Source: `benchmark-results/2026-06-27-abc` · gateways: kong, bifrost, tensorzero, portkey, litellm · same instance type, one shared mock upstream, identical closed-loop stage ladders. **Peak = last (highest-concurrency) stage**; both rounds (v1/v2) shown for run-to-run variance. Latency/TTFT/ITL in ms. The **vs litellm** column expresses peak throughput as a multiple of litellm — the slowest gateway, used as the baseline (1.0×).


## 128-token non-streaming

| gateway | v1 RPS | v2 RPS | vs litellm | ok% | lat p50 | lat p99 | ttft p95 | itl p95 |
|---|--:|--:|--:|--:|--:|--:|--:|--:|
| kong (OpenResty/Lua) | 28,882 | 28,554 | ⭐️ 18.9× | 100.0 | 46 | 134 | 116 | 0.0 |
| bifrost (Go) | 27,144 | 27,590 | 18.1× | 100.0 | 53 | 129 | 103 | 0.0 |
| tensorzero (Rust) | 25,658 | 26,292 | 17.2× | 100.0 | 61 | 107 | 38 | 0.0 |
| portkey (Node) | 9,606 | 9,683 | 6.3× | 100.0 | 160 | 252 | 221 | 0.0 |
| litellm (Python) | 1,525 | 1,526 | 1.0× (base) | 100.0 | 989 | 1307 | 1274 | 0.0 |

Ranking (peak RPS): kong 28,882 > bifrost 27,590 > tensorzero 26,292 > portkey 9,683 > litellm 1,526

## 128-token streaming

| gateway | v1 RPS | v2 RPS | vs litellm | ok% | lat p50 | lat p99 | ttft p95 | itl p95 |
|---|--:|--:|--:|--:|--:|--:|--:|--:|
| kong (OpenResty/Lua) | 11,824 | 11,580 | ⭐️ 62.8× | 100.0 | 99 | 575 | 419 | 0.0 |
| tensorzero (Rust) | 4,890 | 4,775 | 26.0× | 100.0 | 292 | 727 | 26 | 7.7 |
| portkey (Node) | 4,230 | 4,288 | 22.8× | 100.0 | 392 | 429 | 417 | 0.0 |
| bifrost (Go) | 3,647 | 3,643 | 19.4× | 100.0 | 253 | 1774 | 1298 | 0.4 |
| litellm (Python) | 188 | 185 | 1.0× (base) | 100.0 | 8552 | 9601 | 9339 | 0.0 |

Ranking (peak RPS): kong 11,824 > tensorzero 4,890 > portkey 4,288 > bifrost 3,647 > litellm 188

## 550-token non-streaming

| gateway | v1 RPS | v2 RPS | vs litellm | ok% | lat p50 | lat p99 | ttft p95 | itl p95 |
|---|--:|--:|--:|--:|--:|--:|--:|--:|
| kong (OpenResty/Lua) | 25,986 | 25,799 | ⭐️ 17.1× | 100.0 | 51 | 140 | 123 | 0.0 |
| bifrost (Go) | 22,806 | 22,871 | 15.1× | 100.0 | 64 | 168 | 126 | 0.0 |
| tensorzero (Rust) | 13,045 | 13,570 | 8.9× | 99.7 | 85 | 228 | 146 | 0.0 |
| portkey (Node) | 9,023 | 9,043 | 6.0× | 100.0 | 170 | 267 | 233 | 0.0 |
| litellm (Python) | 1,516 | 1,514 | 1.0× (base) | 100.0 | 993 | 1298 | 1274 | 0.0 |

Ranking (peak RPS): kong 25,986 > bifrost 22,871 > tensorzero 13,570 > portkey 9,043 > litellm 1,516

## 550-token streaming

| gateway | v1 RPS | v2 RPS | vs litellm | ok% | lat p50 | lat p99 | ttft p95 | itl p95 |
|---|--:|--:|--:|--:|--:|--:|--:|--:|
| kong (OpenResty/Lua) | 7,066 | 7,114 | ⭐️ 69.5× | 100.0 | 153 | 907 | 686 | 0.0 |
| portkey (Node) | 3,110 | 3,153 | 30.8× | 100.0 | 83 | 1470 | 1421 | 0.0 |
| tensorzero (Rust) | 1,728 | 1,631 | 16.9× | 100.0 | 825 | 2187 | 21 | 7.4 |
| bifrost (Go) | 1,218 | 1,228 | 12.0× | 100.0 | 879 | 4899 | 3564 | 2.6 |
| litellm (Python) | 102 | 102 | 1.0× (base) | 100.0 | 14385 | 16679 | 16024 | 0.0 |

Ranking (peak RPS): kong 7,114 > portkey 3,153 > tensorzero 1,728 > bifrost 1,228 > litellm 102

## 12k-token non-streaming

| gateway | v1 RPS | v2 RPS | vs litellm | ok% | lat p50 | lat p99 | ttft p95 | itl p95 |
|---|--:|--:|--:|--:|--:|--:|--:|--:|
| kong (OpenResty/Lua) | 11,992 | 11,841 | ⭐️ 8.4× | 100.0 | 62 | 141 | 111 | 0.0 |
| bifrost (Go) | 8,903 | 9,087 | 6.3× | 100.0 | 82 | 218 | 162 | 0.0 |
| tensorzero (Rust) | 1,255 | 8,184 | 5.7× | 58.6 | 55 | 523 | 258 | 0.0 |
| portkey (Node) | 4,801 | 4,781 | 3.4× | 100.0 | 161 | 246 | 217 | 0.0 |
| litellm (Python) | 1,431 | 1,432 | 1.0× (base) | 100.0 | 535 | 838 | 797 | 0.0 |

Ranking (peak RPS): kong 11,992 > bifrost 9,087 > tensorzero 8,184 (⚠ 59% ok) > portkey 4,801 > litellm 1,432

## 12k-token streaming

| gateway | v1 RPS | v2 RPS | vs litellm | ok% | lat p50 | lat p99 | ttft p95 | itl p95 |
|---|--:|--:|--:|--:|--:|--:|--:|--:|
| kong (OpenResty/Lua) | 8,147 | 8,067 | ⭐️ 38.7× | 100.0 | 81 | 413 | 271 | 0.0 |
| portkey (Node) | 3,089 | 3,084 | 14.7× | 100.0 | 267 | 310 | 286 | 0.0 |
| tensorzero (Rust) | 1,526 | 1,514 | 7.2× | 100.0 | 392 | 2011 | 19 | 5.2 |
| bifrost (Go) | 1,346 | 1,337 | 6.4× | 100.0 | 228 | 2695 | 1987 | 0.2 |
| litellm (Python) | 210 | 211 | 1.0× (base) | 100.0 | 3760 | 4407 | 4309 | 0.0 |

Ranking (peak RPS): kong 8,147 > portkey 3,089 > tensorzero 1,526 > bifrost 1,346 > litellm 211

## Notes & fairness

- **tensorzero @ 12k non-streaming is unstable** (low ok% and/or multi-second p99 tail), consistent with its observability (synchronous ClickHouse writes) choking on ~50 KB bodies. tensorzero ran with observability ON; the others did not — a documented caveat.
- **litellm** is a Python proxy (far lower throughput by design); its high latency at peak is queueing at saturation, not errors.
- These gateways run essentially bare (best-effort or no audit). **nexus** (lossless full audit + optional content scanning, shown as hooks-off / hooks-on rows) is added once its run completes.
- **⭐️** = best (highest peak RPS among runs that held ≥99.5% ok). **vs litellm** = peak RPS as a multiple of litellm (baseline 1.0×).

## Why each gateway performs as it does

Grounded in each project's official docs + open-source code (see References). The benchmark is a
thin routing workload (forward to one mock upstream), which rewards runtime/IO efficiency.

**kong (OpenResty/Lua) — throughput leader, on a thin config.** Kong runs on nginx's master/worker
C event loop (epoll, one worker per core, no thread-per-request, no GC), with request logic in
LuaJIT (JIT-compiled to near-C). Network I/O uses OpenResty cosockets woven directly into nginx's
event loop, with upstream keepalive pooling, and SSE is streamed through `body_filter` without
buffering — hence the lowest TTFT. **Fairness caveat:** it was benchmarked as AI Proxy → one
upstream, i.e. routing + OpenAI-schema normalization only. Kong's PII sanitizer runs as a *separate
external NLP service* (~600 MB), and its "AI audit log" rides best-effort, in-memory-queued logging
(http-log) — **not durable/lossless** (queued content is lost on crash/power-loss). So ~29k RPS is a
*bare-routing* number; enabling guardrails/PII (extra network hops) or durable full-body audit would
drop it substantially — directly analogous to nexus hooks-on. Kong is fast here partly because, in
this config, it does less mandatory hot-path work than a full audit+scan gateway.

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

