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
| tensorzero | 0.0 | 0.0 | 0 | 0 |

## tensorzero

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 140672 | 7033.6 | 100.0 | 4 | 47 | 56 | 63 | 3 |
| 2 | c100 | 45710 | 2285.5 | 99.8 | 11 | 62 | 116 | 31914 | 10 |
| 3 | c200 | 550935 | 11018.7 | 66.9 | 13 | 62 | 102 | 711 | 17 |
| 4 | c400 | 7 | 0.1 | 0.0 | 120000 | 120000 | 120000 | 120000 | 0 |
| 5 | c800 | 0 | 0.0 | 0.0 | 0 | 0 | 0 | 0 | 0 |

