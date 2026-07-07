# Benchmark report — `nexus-128-stream-hookson-bodieson`

- profile: `stream-128`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `on`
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
| nexus | 13201.7 | 100.0 | 511 | 93 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 216088 | 14405.9 | 100.0 | 3 | 8 | 13 | 22 | 3 |
| 2 | c100 | 218569 | 14571.3 | 100.0 | 5 | 18 | 28 | 42 | 5 |
| 3 | c200 | 218208 | 14547.2 | 100.0 | 9 | 42 | 70 | 105 | 9 |
| 4 | c400 | 202942 | 13529.5 | 100.0 | 20 | 87 | 141 | 226 | 20 |
| 5 | c800 | 571126 | 12691.7 | 100.0 | 46 | 175 | 308 | 503 | 46 |
| 6 | c1200 | 587907 | 13064.6 | 100.0 | 70 | 247 | 398 | 559 | 70 |
| 7 | c1600 | 594076 | 13201.7 | 100.0 | 94 | 345 | 511 | 727 | 93 |

