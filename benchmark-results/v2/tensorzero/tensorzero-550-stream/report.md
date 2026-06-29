# Benchmark report — `tensorzero-550-stream`

- profile: `stream-550`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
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
| tensorzero | 1686.6 | 100.0 | 2187 | 6 |

## tensorzero

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 14541 | 969.4 | 100.0 | 50 | 60 | 80 | 100 | 2 |
| 2 | c100 | 26705 | 1780.3 | 100.0 | 60 | 70 | 80 | 90 | 3 |
| 3 | c200 | 36026 | 2401.7 | 100.0 | 80 | 122 | 150 | 170 | 5 |
| 4 | c400 | 34104 | 2273.6 | 100.0 | 160 | 339 | 443 | 608 | 5 |
| 5 | c800 | 88424 | 1965.0 | 100.0 | 331 | 997 | 1372 | 1749 | 5 |
| 6 | c1200 | 79050 | 1756.7 | 100.0 | 547 | 1667 | 1987 | 2204 | 5 |
| 7 | c1600 | 75896 | 1686.6 | 100.0 | 850 | 1929 | 2187 | 2531 | 6 |

