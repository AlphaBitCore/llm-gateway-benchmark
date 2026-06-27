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
| kong | 11840.8 | 100.0 | 147 | 62 |

## kong

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 208598 | 10429.9 | 100.0 | 4 | 9 | 18 | 34 | 4 |
| 2 | c100 | 240549 | 12027.5 | 100.0 | 7 | 16 | 32 | 55 | 7 |
| 3 | c200 | 601581 | 12031.6 | 100.0 | 14 | 34 | 57 | 90 | 14 |
| 4 | c400 | 597130 | 11942.6 | 100.0 | 31 | 60 | 95 | 351 | 31 |
| 5 | c800 | 592041 | 11840.8 | 100.0 | 62 | 113 | 147 | 294 | 62 |

