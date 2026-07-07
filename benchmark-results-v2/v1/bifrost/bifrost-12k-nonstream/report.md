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
| bifrost | 8873.6 | 100.0 | 220 | 84 |

## bifrost

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 186165 | 9308.2 | 100.0 | 5 | 10 | 15 | 28 | 5 |
| 2 | c100 | 188048 | 9402.4 | 100.0 | 9 | 24 | 35 | 57 | 9 |
| 3 | c200 | 450122 | 9002.4 | 100.0 | 17 | 56 | 80 | 119 | 17 |
| 4 | c400 | 426875 | 8537.5 | 100.0 | 41 | 109 | 146 | 201 | 41 |
| 5 | c800 | 443679 | 8873.6 | 100.0 | 84 | 164 | 220 | 308 | 84 |

