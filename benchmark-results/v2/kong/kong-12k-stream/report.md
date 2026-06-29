# Benchmark report — `kong-12k-stream`

- profile: `stream`  ·  stages: `50:30s,100:30s,200:60s,400:60s,800:60s`  ·  nexus hooks: `off`
- gateways: `kong`
- mock upstream: shared (id `chatcmpl-mock`); all gateways forward to it over the private subnet
- **comparison metric: per-gateway TTFT** — the shared mock's upstream latency
  is common to every gateway, so it cancels in the gateway-to-gateway TTFT delta.

## Generator health (data validity gate)

If any row is INVALID the load generator (not the gateway) was the bottleneck —
those numbers don't count; raise `ulimit -n` on the loadtest box and re-run.

| gateway | verdict |
|---------|---------|
| kong | OK (fd_limit=1048576) |

## Headline (peak stage)

| gateway | rps | ok% | lat_p99 ms | ttft_p95 ms |
|---------|----:|----:|-----------:|------------:|
| kong | 7056.4 | 100.0 | 366 | 99 |

## kong

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 105386 | 5269.3 | 100.0 | 5 | 32 | 79 | 112 | 5 |
| 2 | c100 | 119931 | 5996.6 | 100.0 | 8 | 67 | 124 | 160 | 8 |
| 3 | c200 | 319663 | 6393.3 | 100.0 | 15 | 115 | 170 | 359 | 14 |
| 4 | c400 | 343475 | 6869.5 | 100.0 | 41 | 164 | 220 | 294 | 41 |
| 5 | c800 | 352818 | 7056.4 | 100.0 | 100 | 263 | 366 | 511 | 99 |

