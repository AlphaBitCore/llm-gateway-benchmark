# Benchmark report — `nexus-550-nonstream-hookson-bodieson`

- profile: `nonstream-550`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `on`
- gateways: `nexus`
- mock upstream: shared (id `chatcmpl-mock`); all gateways forward to it over the private subnet
- **comparison metric: per-gateway TTFT** — the shared mock's upstream latency
  is common to every gateway, so it cancels in the gateway-to-gateway TTFT delta.

## Generator health (data validity gate)

If any row is INVALID the load generator (not the gateway) was the bottleneck —
those numbers don't count; raise `ulimit -n` on the loadtest box and re-run.

| gateway | verdict |
|---------|---------|
| nexus | OK (fd_limit=1048576) |

## Headline (peak stage)

| gateway | rps | ok% | lat_p99 ms | ttft_p95 ms |
|---------|----:|----:|-----------:|------------:|
| nexus | 24821.8 | 100.0 | 161 | 59 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 444663 | 29644.2 | 100.0 | 1 | 4 | 7 | 16 | 1 |
| 2 | c100 | 414731 | 27648.7 | 100.0 | 3 | 10 | 18 | 30 | 3 |
| 3 | c200 | 309834 | 20655.6 | 100.0 | 6 | 32 | 55 | 88 | 6 |
| 4 | c400 | 328169 | 21877.9 | 100.0 | 13 | 52 | 83 | 130 | 13 |
| 5 | c800 | 1005585 | 22346.3 | 100.0 | 30 | 83 | 121 | 185 | 30 |
| 6 | c1200 | 1095189 | 24337.5 | 100.0 | 43 | 101 | 149 | 263 | 43 |
| 7 | c1600 | 1116983 | 24821.8 | 100.0 | 59 | 119 | 161 | 234 | 59 |

