# Benchmark report — `bifrost-128-stream`

- profile: `stream-128`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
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
| bifrost | 3549.0 | 100.0 | 1659 | 267 |

## bifrost

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 53396 | 3559.7 | 100.0 | 9 | 43 | 63 | 97 | 7 |
| 2 | c100 | 52286 | 3485.7 | 100.0 | 20 | 82 | 124 | 178 | 17 |
| 3 | c200 | 53282 | 3552.1 | 100.0 | 35 | 166 | 228 | 331 | 31 |
| 4 | c400 | 52690 | 3512.7 | 100.0 | 76 | 331 | 470 | 670 | 67 |
| 5 | c800 | 154264 | 3428.1 | 100.0 | 163 | 674 | 891 | 1282 | 143 |
| 6 | c1200 | 158986 | 3533.0 | 100.0 | 234 | 985 | 1323 | 1782 | 202 |
| 7 | c1600 | 159706 | 3549.0 | 100.0 | 300 | 1307 | 1659 | 2286 | 267 |

