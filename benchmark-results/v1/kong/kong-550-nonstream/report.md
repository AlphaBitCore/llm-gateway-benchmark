# Benchmark report — `kong-550-nonstream`

- profile: `nonstream-550`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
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
| kong | 19566.0 | 100.0 | 168 | 71 |

## kong

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 214684 | 14312.3 | 100.0 | 3 | 6 | 19 | 39 | 3 |
| 2 | c100 | 240138 | 16009.2 | 100.0 | 5 | 13 | 36 | 67 | 5 |
| 3 | c200 | 268204 | 17880.3 | 100.0 | 10 | 21 | 63 | 85 | 10 |
| 4 | c400 | 281544 | 18769.6 | 100.0 | 19 | 38 | 88 | 99 | 19 |
| 5 | c800 | 872091 | 19379.8 | 100.0 | 36 | 100 | 115 | 126 | 36 |
| 6 | c1200 | 872509 | 19389.1 | 100.0 | 53 | 128 | 142 | 157 | 53 |
| 7 | c1600 | 880472 | 19566.0 | 100.0 | 71 | 150 | 168 | 187 | 71 |

