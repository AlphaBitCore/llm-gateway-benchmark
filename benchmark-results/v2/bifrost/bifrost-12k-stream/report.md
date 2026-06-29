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
| bifrost | 1354.9 | 100.0 | 3023 | 178 |

## bifrost

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 28764 | 1438.2 | 100.0 | 32 | 64 | 103 | 137 | 27 |
| 2 | c100 | 28980 | 1449.0 | 100.0 | 61 | 148 | 242 | 329 | 54 |
| 3 | c200 | 70768 | 1415.4 | 100.0 | 98 | 437 | 657 | 961 | 87 |
| 4 | c400 | 69034 | 1380.7 | 100.0 | 143 | 1085 | 1438 | 2171 | 125 |
| 5 | c800 | 67745 | 1354.9 | 100.0 | 203 | 2105 | 3023 | 4243 | 178 |

