# Benchmark report — `bifrost-550-stream`

- profile: `stream-550`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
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
| bifrost | 1218.3 | 100.0 | 4932 | 596 |

## bifrost

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 19082 | 1272.1 | 100.0 | 28 | 104 | 145 | 191 | 21 |
| 2 | c100 | 19136 | 1275.7 | 100.0 | 51 | 206 | 304 | 396 | 36 |
| 3 | c200 | 19120 | 1274.7 | 100.0 | 114 | 441 | 596 | 776 | 63 |
| 4 | c400 | 18618 | 1241.2 | 100.0 | 222 | 940 | 1290 | 1659 | 120 |
| 5 | c800 | 55448 | 1232.2 | 100.0 | 480 | 1896 | 2499 | 3449 | 306 |
| 6 | c1200 | 55436 | 1231.9 | 100.0 | 670 | 2826 | 3793 | 5226 | 456 |
| 7 | c1600 | 54824 | 1218.3 | 100.0 | 854 | 3777 | 4932 | 6668 | 596 |

