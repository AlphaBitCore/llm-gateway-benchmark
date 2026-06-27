# Benchmark report — `kong-128-nonstream`

- profile: `nonstream-128`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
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
| kong | 28882.1 | 100.0 | 134 | 46 |

## kong

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 324357 | 21623.8 | 100.0 | 2 | 5 | 18 | 41 | 2 |
| 2 | c100 | 360062 | 24004.1 | 100.0 | 3 | 8 | 33 | 63 | 3 |
| 3 | c200 | 363861 | 24257.4 | 100.0 | 6 | 17 | 62 | 94 | 6 |
| 4 | c400 | 447631 | 29842.1 | 100.0 | 11 | 24 | 67 | 78 | 11 |
| 5 | c800 | 1322702 | 29393.4 | 100.0 | 22 | 74 | 89 | 97 | 22 |
| 6 | c1200 | 1314462 | 29210.3 | 100.0 | 34 | 96 | 113 | 124 | 34 |
| 7 | c1600 | 1299693 | 28882.1 | 100.0 | 46 | 116 | 134 | 144 | 46 |

