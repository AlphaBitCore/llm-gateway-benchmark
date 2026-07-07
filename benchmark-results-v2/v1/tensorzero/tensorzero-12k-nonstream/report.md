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
| tensorzero | 7934.1 | 52.7 | 343 | 71 |

## tensorzero

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 129910 | 6495.5 | 100.0 | 4 | 47 | 58 | 80 | 4 |
| 2 | c100 | 309528 | 15476.4 | 41.1 | 1 | 17 | 60 | 203 | 7 |
| 3 | c200 | 71270 | 1425.4 | 99.7 | 24 | 118 | 220 | 32702 | 21 |
| 4 | c400 | 125904 | 2518.1 | 99.7 | 44 | 151 | 278 | 79235 | 36 |
| 5 | c800 | 396705 | 7934.1 | 52.7 | 33 | 179 | 343 | 22479 | 71 |

