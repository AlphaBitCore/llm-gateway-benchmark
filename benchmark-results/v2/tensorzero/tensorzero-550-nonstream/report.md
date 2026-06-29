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
| tensorzero | 20686.7 | 100.0 | 140 | 66 |

## tensorzero

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 88965 | 5931.0 | 100.0 | 1 | 50 | 58 | 60 | 1 |
| 2 | c100 | 211323 | 14088.2 | 100.0 | 1 | 49 | 58 | 61 | 1 |
| 3 | c200 | 319805 | 21320.3 | 100.0 | 5 | 51 | 61 | 67 | 4 |
| 4 | c400 | 329372 | 21958.1 | 100.0 | 11 | 60 | 70 | 81 | 10 |
| 5 | c800 | 788637 | 17525.3 | 100.0 | 40 | 93 | 130 | 229 | 30 |
| 6 | c1200 | 3 | 0.1 | 0.0 | 45482 | 58851 | 58851 | 58851 | 0 |
| 7 | c1600 | 930903 | 20686.7 | 100.0 | 75 | 116 | 140 | 178 | 66 |

