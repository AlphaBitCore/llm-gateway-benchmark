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
| tensorzero | 1255.5 | 98.8 | 119800 | 84 |

## tensorzero

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 128804 | 6440.2 | 100.0 | 4 | 48 | 59 | 81 | 3 |
| 2 | c100 | 327154 | 16357.7 | 46.4 | 1 | 18 | 60 | 151 | 7 |
| 3 | c200 | 461776 | 9235.5 | 61.3 | 11 | 63 | 120 | 372 | 16 |
| 4 | c400 | 318211 | 6364.2 | 51.6 | 14 | 90 | 218 | 19202 | 33 |
| 5 | c800 | 62774 | 1255.5 | 98.8 | 100 | 349 | 119800 | 119800 | 84 |

