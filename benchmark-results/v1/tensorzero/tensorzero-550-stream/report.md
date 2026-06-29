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
| tensorzero | 1632.6 | 100.0 | 2269 | 7 |

## tensorzero

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 14726 | 981.7 | 100.0 | 50 | 60 | 70 | 100 | 2 |
| 2 | c100 | 26502 | 1766.8 | 100.0 | 60 | 70 | 80 | 90 | 3 |
| 3 | c200 | 34245 | 2283.0 | 100.0 | 81 | 130 | 150 | 180 | 5 |
| 4 | c400 | 32418 | 2161.2 | 100.0 | 169 | 355 | 493 | 694 | 6 |
| 5 | c800 | 85560 | 1901.3 | 100.0 | 335 | 1030 | 1454 | 1815 | 5 |
| 6 | c1200 | 74580 | 1657.3 | 100.0 | 592 | 1741 | 2093 | 2400 | 5 |
| 7 | c1600 | 73469 | 1632.6 | 100.0 | 870 | 2011 | 2269 | 2433 | 7 |

