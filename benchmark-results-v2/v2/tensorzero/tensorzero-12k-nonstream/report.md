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
| tensorzero | 3691.5 | 100.0 | 478 | 81 |

## tensorzero

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 115837 | 5791.9 | 100.0 | 4 | 48 | 63 | 164 | 4 |
| 2 | c100 | 330788 | 16539.4 | 39.7 | 1 | 15 | 59 | 106 | 8 |
| 3 | c200 | 66093 | 1321.9 | 99.7 | 25 | 114 | 208 | 119800 | 22 |
| 4 | c400 | 208761 | 4175.2 | 100.0 | 44 | 146 | 262 | 36045 | 36 |
| 5 | c800 | 184573 | 3691.5 | 100.0 | 92 | 294 | 478 | 32178 | 81 |

