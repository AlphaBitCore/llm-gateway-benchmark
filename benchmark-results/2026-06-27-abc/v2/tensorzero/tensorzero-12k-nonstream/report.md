# Benchmark report — `tensorzero-12k-nonstream`

- profile: `nonstream`  ·  stages: `50:30s,100:30s,200:60s,400:60s,800:60s`  ·  nexus hooks: `off`
- gateways: `tensorzero`
- mock upstream: shared (id `chatcmpl-mock`); all gateways forward to it over the private subnet
- **comparison metric: per-gateway TTFT** — the shared mock's upstream latency
  is common to every gateway, so it cancels in the gateway-to-gateway TTFT delta.

## Generator health (data validity gate)

If any row is INVALID the load generator (not the gateway) was the bottleneck —
those numbers don't count; raise `ulimit -n` on the loadtest box and re-run.

| gateway | verdict |
|---------|---------|
| tensorzero | OK (fd_limit=1048576) |

## Headline (peak stage)

| gateway | rps | ok% | lat_p99 ms | ttft_p95 ms |
|---------|----:|----:|-----------:|------------:|
| tensorzero | 8183.9 | 58.6 | 523 | 82 |

## tensorzero

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 133490 | 6674.5 | 100.0 | 4 | 47 | 58 | 89 | 3 |
| 2 | c100 | 54127 | 2706.3 | 99.8 | 10 | 60 | 147 | 53346 | 9 |
| 3 | c200 | 490756 | 9815.1 | 65.7 | 14 | 68 | 129 | 349 | 18 |
| 4 | c400 | 703626 | 14072.5 | 45.8 | 5 | 83 | 169 | 956 | 32 |
| 5 | c800 | 409194 | 8183.9 | 58.6 | 55 | 228 | 523 | 45744 | 82 |

