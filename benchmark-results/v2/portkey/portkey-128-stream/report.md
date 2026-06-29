# Benchmark report — `portkey-128-stream`

- profile: `stream-128`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
- gateways: `portkey`
- mock upstream: shared (id `chatcmpl-mock`); all gateways forward to it over the private subnet
- **comparison metric: per-gateway TTFT** — the shared mock's upstream latency
  is common to every gateway, so it cancels in the gateway-to-gateway TTFT delta.

## Generator health (data validity gate)

If any row is INVALID the load generator (not the gateway) was the bottleneck —
those numbers don't count; raise `ulimit -n` on the loadtest box and re-run.

| gateway | verdict |
|---------|---------|
| portkey | OK (fd_limit=1048576) |

## Headline (peak stage)

| gateway | rps | ok% | lat_p99 ms | ttft_p95 ms |
|---------|----:|----:|-----------:|------------:|
| portkey | 4295.8 | 100.0 | 429 | 390 |

## portkey

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 25490 | 1699.3 | 100.0 | 29 | 31 | 34 | 50 | 29 |
| 2 | c100 | 48621 | 3241.4 | 100.0 | 30 | 36 | 41 | 53 | 30 |
| 3 | c200 | 64334 | 4288.9 | 100.0 | 45 | 61 | 72 | 115 | 45 |
| 4 | c400 | 64764 | 4317.6 | 100.0 | 94 | 111 | 123 | 164 | 94 |
| 5 | c800 | 193272 | 4294.9 | 100.0 | 193 | 211 | 224 | 265 | 193 |
| 6 | c1200 | 193292 | 4295.4 | 100.0 | 292 | 312 | 325 | 364 | 292 |
| 7 | c1600 | 193309 | 4295.8 | 100.0 | 390 | 415 | 429 | 466 | 390 |

