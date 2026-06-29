# Benchmark report — `kong-550-stream`

- profile: `stream-550`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
- gateways: `kong`
- mock upstream: shared (id `chatcmpl-mock`); all gateways forward to it over the private subnet
- **comparison metric: per-gateway TTFT** — the shared mock's upstream latency
  is common to every gateway, so it cancels in the gateway-to-gateway TTFT delta.

## Generator health (data validity gate)

If any row is INVALID the load generator (not the gateway) was the bottleneck —
those numbers don't count; raise `ulimit -n` on the loadtest box and re-run.

| gateway | verdict |
|---------|---------|
| kong | OK (fd_limit=1048576) |

## Headline (peak stage)

| gateway | rps | ok% | lat_p99 ms | ttft_p95 ms |
|---------|----:|----:|-----------:|------------:|
| kong | 6338.6 | 100.0 | 989 | 155 |

## kong

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 67236 | 4482.4 | 100.0 | 4 | 55 | 106 | 140 | 3 |
| 2 | c100 | 77110 | 5140.7 | 100.0 | 7 | 93 | 138 | 181 | 5 |
| 3 | c200 | 85006 | 5667.1 | 100.0 | 15 | 130 | 173 | 225 | 13 |
| 4 | c400 | 90514 | 6034.3 | 100.0 | 48 | 183 | 247 | 359 | 46 |
| 5 | c800 | 278203 | 6182.3 | 100.0 | 97 | 366 | 616 | 801 | 94 |
| 6 | c1200 | 283941 | 6309.8 | 100.0 | 131 | 608 | 784 | 874 | 128 |
| 7 | c1600 | 285236 | 6338.6 | 100.0 | 157 | 797 | 989 | 1143 | 155 |

