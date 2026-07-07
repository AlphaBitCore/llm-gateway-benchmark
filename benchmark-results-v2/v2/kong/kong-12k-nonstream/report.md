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
| kong | 9797.0 | 100.0 | 177 | 76 |

## kong

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 155770 | 7788.5 | 100.0 | 5 | 14 | 23 | 47 | 5 |
| 2 | c100 | 161916 | 8095.8 | 100.0 | 12 | 22 | 43 | 73 | 12 |
| 3 | c200 | 443287 | 8865.7 | 100.0 | 20 | 40 | 78 | 112 | 20 |
| 4 | c400 | 469018 | 9380.4 | 100.0 | 39 | 71 | 120 | 325 | 39 |
| 5 | c800 | 489851 | 9797.0 | 100.0 | 76 | 143 | 177 | 265 | 76 |

