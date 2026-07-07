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
| tensorzero | 1469.2 | 100.0 | 2531 | 7 |

## tensorzero

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 14688 | 979.2 | 100.0 | 50 | 60 | 90 | 120 | 2 |
| 2 | c100 | 26461 | 1764.1 | 100.0 | 60 | 70 | 80 | 90 | 3 |
| 3 | c200 | 34525 | 2301.7 | 100.0 | 80 | 130 | 150 | 180 | 5 |
| 4 | c400 | 31976 | 2131.7 | 100.0 | 169 | 359 | 480 | 629 | 5 |
| 5 | c800 | 82703 | 1837.8 | 100.0 | 353 | 1022 | 1364 | 1765 | 5 |
| 6 | c1200 | 73547 | 1634.4 | 100.0 | 616 | 1692 | 2085 | 2335 | 5 |
| 7 | c1600 | 66115 | 1469.2 | 100.0 | 977 | 2269 | 2531 | 2728 | 7 |

