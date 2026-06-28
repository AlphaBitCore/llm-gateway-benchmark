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
| bifrost | 8903.3 | 100.0 | 222 | 84 |

## bifrost

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 191573 | 9578.6 | 100.0 | 5 | 9 | 14 | 24 | 5 |
| 2 | c100 | 183243 | 9162.1 | 100.0 | 9 | 24 | 34 | 52 | 9 |
| 3 | c200 | 469101 | 9382.0 | 100.0 | 17 | 54 | 77 | 112 | 17 |
| 4 | c400 | 455269 | 9105.4 | 100.0 | 38 | 103 | 138 | 185 | 38 |
| 5 | c800 | 445163 | 8903.3 | 100.0 | 84 | 165 | 222 | 306 | 84 |

