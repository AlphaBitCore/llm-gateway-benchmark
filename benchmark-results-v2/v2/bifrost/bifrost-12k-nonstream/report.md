# Benchmark report — `bifrost-12k-nonstream`

- profile: `nonstream`  ·  stages: `50:30s,100:30s,200:60s,400:60s,800:60s`  ·  nexus hooks: `off`
- gateways: `bifrost`
- mock upstream: shared (id `chatcmpl-mock`); all gateways forward to it over the private subnet
- **comparison metric: per-gateway TTFT** — the shared mock's upstream latency
  is common to every gateway, so it cancels in the gateway-to-gateway TTFT delta.

## Generator health (data validity gate)

If any row is INVALID the load generator (not the gateway) was the bottleneck —
those numbers don't count; raise `ulimit -n` on the loadtest box and re-run.

| gateway | verdict |
|---------|---------|
| bifrost | OK (fd_limit=1048576) |

## Headline (peak stage)

| gateway | rps | ok% | lat_p99 ms | ttft_p95 ms |
|---------|----:|----:|-----------:|------------:|
| bifrost | 8277.2 | 100.0 | 237 | 90 |

## bifrost

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 190866 | 9543.3 | 100.0 | 5 | 10 | 14 | 24 | 5 |
| 2 | c100 | 188463 | 9423.1 | 100.0 | 9 | 24 | 34 | 50 | 9 |
| 3 | c200 | 450296 | 9005.9 | 100.0 | 17 | 57 | 80 | 111 | 17 |
| 4 | c400 | 440390 | 8807.8 | 100.0 | 40 | 105 | 142 | 195 | 40 |
| 5 | c800 | 413858 | 8277.2 | 100.0 | 90 | 177 | 237 | 329 | 90 |

