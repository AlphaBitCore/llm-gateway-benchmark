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
| bifrost | 1332.7 | 100.0 | 2826 | 196 |

## bifrost

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 27537 | 1376.8 | 100.0 | 33 | 68 | 109 | 146 | 28 |
| 2 | c100 | 27432 | 1371.6 | 100.0 | 61 | 186 | 290 | 361 | 54 |
| 3 | c200 | 67237 | 1344.7 | 100.0 | 100 | 488 | 698 | 1053 | 89 |
| 4 | c400 | 64188 | 1283.8 | 100.0 | 176 | 1085 | 1536 | 2253 | 155 |
| 5 | c800 | 66634 | 1332.7 | 100.0 | 224 | 2036 | 2826 | 3875 | 196 |

