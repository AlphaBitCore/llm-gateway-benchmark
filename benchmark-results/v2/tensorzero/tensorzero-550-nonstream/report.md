# Benchmark report — `tensorzero-550-nonstream`

- profile: `nonstream-550`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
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
| tensorzero | 13569.8 | 99.7 | 228 | 73 |

## tensorzero

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 86024 | 5734.9 | 100.0 | 1 | 50 | 59 | 60 | 1 |
| 2 | c100 | 208671 | 13911.4 | 100.0 | 1 | 50 | 59 | 61 | 1 |
| 3 | c200 | 344789 | 22985.9 | 100.0 | 4 | 50 | 60 | 66 | 4 |
| 4 | c400 | 336433 | 22428.9 | 100.0 | 11 | 60 | 69 | 81 | 9 |
| 5 | c800 | 437343 | 9718.7 | 99.8 | 35 | 90 | 135 | 35783 | 27 |
| 6 | c1200 | 1021662 | 22703.6 | 100.0 | 50 | 89 | 106 | 126 | 45 |
| 7 | c1600 | 610641 | 13569.8 | 99.7 | 85 | 155 | 228 | 119800 | 73 |

