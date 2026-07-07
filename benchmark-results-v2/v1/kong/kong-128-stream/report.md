# Benchmark report — `kong-128-stream`

- profile: `stream-128`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
- gateways: `kong`
- mock upstream: shared (id `chatcmpl-mock`); all gateways forward to it over the private subnet
- **comparison metric: per-gateway TTFT** — the shared mock's upstream latency
  is common to every gateway, so it cancels in the gateway-to-gateway TTFT delta.

## Generator health (data validity gate)

If any row is INVALID the load generator (not the gateway) was the bottleneck —
those numbers don't count; raise `ulimit -n` on the loadtest box and re-run.

| gateway | verdict |
|---------|---------|
| kong | OK (fd_limit=1048576) |

## Headline (peak stage)

| gateway | rps | ok% | lat_p99 ms | ttft_p95 ms |
|---------|----:|----:|-----------:|------------:|
| kong | 8626.8 | 100.0 | 682 | 134 |

## kong

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 80582 | 5372.1 | 100.0 | 3 | 48 | 104 | 136 | 3 |
| 2 | c100 | 93976 | 6265.1 | 100.0 | 5 | 85 | 131 | 180 | 4 |
| 3 | c200 | 106821 | 7121.4 | 100.0 | 8 | 124 | 166 | 202 | 8 |
| 4 | c400 | 118339 | 7889.3 | 100.0 | 28 | 166 | 218 | 255 | 27 |
| 5 | c800 | 375280 | 8339.6 | 100.0 | 76 | 261 | 355 | 468 | 75 |
| 6 | c1200 | 384861 | 8552.5 | 100.0 | 107 | 413 | 575 | 739 | 106 |
| 7 | c1600 | 388205 | 8626.8 | 100.0 | 135 | 547 | 682 | 784 | 134 |

