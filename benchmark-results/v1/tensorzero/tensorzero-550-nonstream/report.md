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
| tensorzero | 13045.1 | 99.7 | 180 | 68 |

## tensorzero

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 87613 | 5840.9 | 100.0 | 1 | 50 | 59 | 60 | 1 |
| 2 | c100 | 186684 | 12445.6 | 100.0 | 1 | 50 | 59 | 61 | 1 |
| 3 | c200 | 307435 | 20495.7 | 100.0 | 5 | 51 | 61 | 68 | 4 |
| 4 | c400 | 335740 | 22382.7 | 100.0 | 11 | 60 | 69 | 80 | 10 |
| 5 | c800 | 595825 | 13240.6 | 99.9 | 36 | 90 | 121 | 36045 | 27 |
| 6 | c1200 | 1034039 | 22978.6 | 100.0 | 49 | 90 | 107 | 126 | 43 |
| 7 | c1600 | 587030 | 13045.1 | 99.7 | 81 | 140 | 180 | 34210 | 68 |

