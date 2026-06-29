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
| tensorzero | 465.3 | 100.0 | 91488 | 112 |

## tensorzero

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 129108 | 6455.4 | 100.0 | 4 | 48 | 58 | 81 | 3 |
| 2 | c100 | 68535 | 3426.8 | 99.9 | 10 | 57 | 103 | 119800 | 9 |
| 3 | c200 | 1797 | 35.9 | 91.5 | 14 | 119800 | 119800 | 119800 | 13 |
| 4 | c400 | 435615 | 8712.3 | 57.1 | 20 | 100 | 193 | 1042 | 33 |
| 5 | c800 | 23266 | 465.3 | 100.0 | 127 | 530 | 91488 | 92013 | 112 |

