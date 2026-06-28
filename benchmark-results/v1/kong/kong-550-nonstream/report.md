# Benchmark report — `kong-550-nonstream`

- profile: `nonstream-550`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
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
| kong | 19332.8 | 100.0 | 183 | 71 |

## kong

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 209658 | 13977.2 | 100.0 | 3 | 6 | 20 | 38 | 3 |
| 2 | c100 | 235667 | 15711.1 | 100.0 | 5 | 12 | 36 | 66 | 5 |
| 3 | c200 | 262118 | 17474.5 | 100.0 | 9 | 22 | 65 | 87 | 9 |
| 4 | c400 | 277465 | 18497.7 | 100.0 | 19 | 39 | 89 | 100 | 19 |
| 5 | c800 | 862398 | 19164.4 | 100.0 | 36 | 101 | 118 | 126 | 36 |
| 6 | c1200 | 862537 | 19167.5 | 100.0 | 54 | 131 | 147 | 159 | 54 |
| 7 | c1600 | 869975 | 19332.8 | 100.0 | 71 | 156 | 183 | 200 | 71 |

