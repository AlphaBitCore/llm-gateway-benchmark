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
| kong | 28553.8 | 100.0 | 135 | 49 |

## kong

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 374741 | 24982.7 | 100.0 | 1 | 5 | 12 | 31 | 1 |
| 2 | c100 | 409986 | 27332.4 | 100.0 | 3 | 8 | 23 | 46 | 3 |
| 3 | c200 | 443549 | 29569.9 | 100.0 | 5 | 15 | 43 | 67 | 5 |
| 4 | c400 | 443804 | 29586.9 | 100.0 | 11 | 26 | 69 | 81 | 11 |
| 5 | c800 | 1305651 | 29014.5 | 100.0 | 23 | 72 | 91 | 104 | 23 |
| 6 | c1200 | 1288198 | 28626.6 | 100.0 | 35 | 98 | 113 | 125 | 35 |
| 7 | c1600 | 1284919 | 28553.8 | 100.0 | 49 | 119 | 135 | 143 | 49 |

