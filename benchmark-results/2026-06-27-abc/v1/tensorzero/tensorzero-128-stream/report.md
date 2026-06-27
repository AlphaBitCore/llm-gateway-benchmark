# Benchmark report — `tensorzero-128-stream`

- profile: `stream-128`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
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
| tensorzero | 4890.3 | 100.0 | 727 | 10 |

## tensorzero

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 14943 | 996.2 | 100.0 | 50 | 60 | 60 | 60 | 1 |
| 2 | c100 | 29913 | 1994.2 | 100.0 | 50 | 60 | 60 | 60 | 2 |
| 3 | c200 | 57910 | 3860.7 | 100.0 | 50 | 60 | 70 | 80 | 2 |
| 4 | c400 | 93507 | 6233.8 | 100.0 | 61 | 90 | 110 | 121 | 5 |
| 5 | c800 | 242439 | 5387.5 | 100.0 | 132 | 294 | 404 | 539 | 7 |
| 6 | c1200 | 231014 | 5133.6 | 100.0 | 193 | 517 | 645 | 735 | 8 |
| 7 | c1600 | 220065 | 4890.3 | 100.0 | 292 | 637 | 727 | 805 | 10 |

