# Benchmark report — `bifrost-12k-stream`

- profile: `stream`  ·  stages: `50:30s,100:30s,200:60s,400:60s,800:60s`  ·  nexus hooks: `off`
- gateways: `bifrost`
- mock upstream: shared (id `chatcmpl-mock`); all gateways forward to it over the private subnet
- **comparison metric: per-gateway TTFT** — the shared mock's upstream latency
  is common to every gateway, so it cancels in the gateway-to-gateway TTFT delta.

## Generator health (data validity gate)

If any row is INVALID the load generator (not the gateway) was the bottleneck —
those numbers don't count; raise `ulimit -n` on the loadtest box and re-run.

| gateway | verdict |
|---------|---------|
| bifrost | OK (fd_limit=1048576) |

## Headline (peak stage)

| gateway | rps | ok% | lat_p99 ms | ttft_p95 ms |
|---------|----:|----:|-----------:|------------:|
| bifrost | 1351.4 | 100.0 | 2925 | 187 |

## bifrost

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 28629 | 1431.5 | 100.0 | 32 | 66 | 110 | 144 | 27 |
| 2 | c100 | 28895 | 1444.8 | 100.0 | 59 | 162 | 265 | 329 | 53 |
| 3 | c200 | 70257 | 1405.1 | 100.0 | 92 | 488 | 674 | 993 | 83 |
| 4 | c400 | 69028 | 1380.6 | 100.0 | 133 | 1053 | 1438 | 1995 | 116 |
| 5 | c800 | 67569 | 1351.4 | 100.0 | 217 | 2085 | 2925 | 4342 | 187 |

