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
| portkey | 4288.3 | 100.0 | 429 | 390 |

## portkey

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 25639 | 1709.3 | 100.0 | 29 | 31 | 35 | 46 | 29 |
| 2 | c100 | 48961 | 3264.1 | 100.0 | 30 | 36 | 41 | 54 | 30 |
| 3 | c200 | 64196 | 4279.7 | 100.0 | 45 | 61 | 73 | 120 | 45 |
| 4 | c400 | 64672 | 4311.5 | 100.0 | 94 | 112 | 125 | 163 | 94 |
| 5 | c800 | 192227 | 4271.7 | 100.0 | 194 | 215 | 227 | 265 | 194 |
| 6 | c1200 | 192657 | 4281.3 | 100.0 | 294 | 314 | 327 | 364 | 292 |
| 7 | c1600 | 192975 | 4288.3 | 100.0 | 392 | 417 | 429 | 464 | 390 |

