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
| bifrost | 28514.1 | 100.0 | 125 | 51 |

## bifrost

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 432256 | 28817.1 | 100.0 | 1 | 4 | 6 | 12 | 1 |
| 2 | c100 | 450863 | 30057.5 | 100.0 | 3 | 8 | 14 | 25 | 3 |
| 3 | c200 | 449980 | 29998.7 | 100.0 | 5 | 18 | 30 | 46 | 5 |
| 4 | c400 | 444888 | 29659.2 | 100.0 | 10 | 35 | 52 | 75 | 10 |
| 5 | c800 | 1319327 | 29318.4 | 100.0 | 24 | 58 | 79 | 114 | 24 |
| 6 | c1200 | 1275454 | 28343.4 | 100.0 | 39 | 82 | 108 | 154 | 39 |
| 7 | c1600 | 1283134 | 28514.1 | 100.0 | 52 | 100 | 125 | 179 | 51 |

