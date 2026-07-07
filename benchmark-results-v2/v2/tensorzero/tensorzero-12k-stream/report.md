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
| tensorzero | 1326.2 | 100.0 | 2335 | 6 |

## tensorzero

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 18063 | 903.1 | 100.0 | 50 | 70 | 130 | 160 | 3 |
| 2 | c100 | 30943 | 1547.2 | 100.0 | 60 | 90 | 100 | 120 | 5 |
| 3 | c200 | 82903 | 1658.1 | 100.0 | 110 | 200 | 250 | 321 | 7 |
| 4 | c400 | 69901 | 1398.0 | 100.0 | 240 | 649 | 928 | 1176 | 6 |
| 5 | c800 | 66311 | 1326.2 | 100.0 | 441 | 1585 | 2335 | 3006 | 6 |

