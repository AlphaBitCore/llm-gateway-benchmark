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
| kong | 20910.8 | 100.0 | 160 | 65 |

## kong

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 226001 | 15066.7 | 100.0 | 3 | 7 | 17 | 41 | 3 |
| 2 | c100 | 258679 | 17245.3 | 100.0 | 4 | 12 | 32 | 66 | 4 |
| 3 | c200 | 285809 | 19053.9 | 100.0 | 8 | 19 | 57 | 83 | 8 |
| 4 | c400 | 299663 | 19977.5 | 100.0 | 17 | 35 | 85 | 96 | 17 |
| 5 | c800 | 922667 | 20503.7 | 100.0 | 34 | 96 | 114 | 125 | 34 |
| 6 | c1200 | 932302 | 20717.8 | 100.0 | 50 | 124 | 138 | 148 | 50 |
| 7 | c1600 | 940987 | 20910.8 | 100.0 | 65 | 146 | 160 | 174 | 65 |

