# Benchmark report — `kong-12k-nonstream`

- profile: `nonstream`  ·  stages: `50:30s,100:30s,200:60s,400:60s,800:60s`  ·  nexus hooks: `off`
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
| kong | 10272.7 | 100.0 | 170 | 73 |

## kong

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 174698 | 8734.9 | 100.0 | 5 | 10 | 21 | 39 | 5 |
| 2 | c100 | 183269 | 9163.5 | 100.0 | 10 | 18 | 38 | 61 | 10 |
| 3 | c200 | 479984 | 9599.7 | 100.0 | 20 | 35 | 71 | 100 | 20 |
| 4 | c400 | 504309 | 10086.2 | 100.0 | 36 | 67 | 108 | 159 | 36 |
| 5 | c800 | 513635 | 10272.7 | 100.0 | 73 | 136 | 170 | 269 | 73 |

