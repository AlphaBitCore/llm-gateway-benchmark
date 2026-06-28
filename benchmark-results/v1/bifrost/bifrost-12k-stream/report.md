# Benchmark report — `bifrost-12k-stream`

- profile: `stream`  ·  stages: `50:30s,100:30s,200:60s,400:60s,800:60s`  ·  nexus hooks: `off`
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
| bifrost | 1345.8 | 100.0 | 2695 | 199 |

## bifrost

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 28258 | 1412.9 | 100.0 | 32 | 66 | 110 | 143 | 27 |
| 2 | c100 | 28139 | 1407.0 | 100.0 | 61 | 169 | 265 | 339 | 55 |
| 3 | c200 | 68441 | 1368.8 | 100.0 | 98 | 474 | 690 | 993 | 87 |
| 4 | c400 | 67073 | 1341.5 | 100.0 | 159 | 1022 | 1454 | 2068 | 141 |
| 5 | c800 | 67289 | 1345.8 | 100.0 | 228 | 2052 | 2695 | 3908 | 199 |

