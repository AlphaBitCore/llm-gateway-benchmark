# Benchmark report — `tensorzero-128-nonstream`

- profile: `nonstream-128`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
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
| tensorzero | 24361.3 | 100.0 | 120 | 18 |

## tensorzero

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 20317 | 1354.5 | 100.0 | 50 | 59 | 60 | 60 | 1 |
| 2 | c100 | 36198 | 2413.2 | 100.0 | 50 | 60 | 60 | 60 | 1 |
| 3 | c200 | 65736 | 4382.4 | 100.0 | 50 | 60 | 60 | 61 | 2 |
| 4 | c400 | 122298 | 8153.2 | 100.0 | 50 | 60 | 61 | 70 | 3 |
| 5 | c800 | 696075 | 15468.3 | 100.0 | 51 | 68 | 70 | 80 | 5 |
| 6 | c1200 | 973495 | 21633.2 | 100.0 | 60 | 72 | 90 | 182 | 9 |
| 7 | c1600 | 1096258 | 24361.3 | 100.0 | 69 | 100 | 120 | 160 | 18 |

