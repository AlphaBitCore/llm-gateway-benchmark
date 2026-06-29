# Benchmark report — `tensorzero-12k-stream`

- profile: `stream`  ·  stages: `50:30s,100:30s,200:60s,400:60s,800:60s`  ·  nexus hooks: `off`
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
| tensorzero | 1381.9 | 100.0 | 2318 | 6 |

## tensorzero

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 17856 | 892.8 | 100.0 | 50 | 70 | 120 | 150 | 3 |
| 2 | c100 | 32720 | 1636.0 | 100.0 | 60 | 80 | 90 | 110 | 5 |
| 3 | c200 | 89746 | 1794.9 | 100.0 | 109 | 180 | 221 | 280 | 7 |
| 4 | c400 | 75659 | 1513.2 | 100.0 | 226 | 588 | 817 | 1022 | 7 |
| 5 | c800 | 69096 | 1381.9 | 100.0 | 415 | 1610 | 2318 | 2826 | 6 |

