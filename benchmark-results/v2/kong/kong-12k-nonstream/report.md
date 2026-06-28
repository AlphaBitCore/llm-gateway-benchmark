# Benchmark report — `kong-12k-nonstream`

- profile: `nonstream`  ·  stages: `50:30s,100:30s,200:60s,400:60s,800:60s`  ·  nexus hooks: `off`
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
| kong | 10222.3 | 100.0 | 163 | 73 |

## kong

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 168967 | 8448.4 | 100.0 | 5 | 10 | 22 | 40 | 5 |
| 2 | c100 | 181896 | 9094.8 | 100.0 | 10 | 18 | 40 | 63 | 10 |
| 3 | c200 | 477285 | 9545.7 | 100.0 | 19 | 36 | 71 | 99 | 19 |
| 4 | c400 | 501992 | 10039.8 | 100.0 | 36 | 63 | 107 | 280 | 36 |
| 5 | c800 | 511114 | 10222.3 | 100.0 | 73 | 132 | 163 | 386 | 73 |

