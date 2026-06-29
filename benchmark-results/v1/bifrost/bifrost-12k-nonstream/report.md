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
| bifrost | 9062.2 | 100.0 | 223 | 82 |

## bifrost

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 189063 | 9453.1 | 100.0 | 5 | 10 | 14 | 24 | 5 |
| 2 | c100 | 196975 | 9848.8 | 100.0 | 9 | 22 | 32 | 48 | 9 |
| 3 | c200 | 467631 | 9352.6 | 100.0 | 17 | 54 | 76 | 108 | 17 |
| 4 | c400 | 443442 | 8868.8 | 100.0 | 39 | 105 | 142 | 196 | 39 |
| 5 | c800 | 453110 | 9062.2 | 100.0 | 82 | 164 | 223 | 308 | 82 |

