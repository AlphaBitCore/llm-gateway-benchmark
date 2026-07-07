# Benchmark report — `portkey-128-nonstream`

- profile: `nonstream-128`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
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
| portkey | 9487.2 | 100.0 | 380 | 154 |

## portkey

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 147218 | 9814.5 | 100.0 | 4 | 14 | 22 | 67 | 4 |
| 2 | c100 | 150287 | 10019.1 | 100.0 | 8 | 21 | 34 | 78 | 8 |
| 3 | c200 | 152967 | 10197.8 | 100.0 | 17 | 32 | 59 | 97 | 16 |
| 4 | c400 | 143865 | 9591.0 | 100.0 | 38 | 64 | 108 | 133 | 38 |
| 5 | c800 | 431451 | 9587.8 | 100.0 | 81 | 116 | 160 | 183 | 81 |
| 6 | c1200 | 446371 | 9919.4 | 100.0 | 105 | 273 | 327 | 390 | 105 |
| 7 | c1600 | 426924 | 9487.2 | 100.0 | 154 | 296 | 380 | 458 | 154 |

