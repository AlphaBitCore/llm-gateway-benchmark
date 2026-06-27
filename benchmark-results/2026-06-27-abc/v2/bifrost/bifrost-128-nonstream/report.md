# Benchmark report — `bifrost-128-nonstream`

- profile: `nonstream-128`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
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
| bifrost | 27590.3 | 100.0 | 129 | 53 |

## bifrost

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 427638 | 28509.2 | 100.0 | 1 | 4 | 6 | 13 | 1 |
| 2 | c100 | 445056 | 29670.4 | 100.0 | 3 | 8 | 14 | 24 | 3 |
| 3 | c200 | 440516 | 29367.7 | 100.0 | 5 | 18 | 30 | 45 | 5 |
| 4 | c400 | 429320 | 28621.3 | 100.0 | 11 | 36 | 54 | 77 | 11 |
| 5 | c800 | 1280268 | 28450.4 | 100.0 | 25 | 60 | 81 | 120 | 25 |
| 6 | c1200 | 1225354 | 27230.1 | 100.0 | 40 | 86 | 113 | 164 | 40 |
| 7 | c1600 | 1241563 | 27590.3 | 100.0 | 53 | 103 | 129 | 187 | 53 |

