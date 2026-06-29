# Benchmark report — `kong-12k-stream`

- profile: `stream`  ·  stages: `50:30s,100:30s,200:60s,400:60s,800:60s`  ·  nexus hooks: `off`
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
| kong | 7012.8 | 100.0 | 355 | 100 |

## kong

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 104277 | 5213.9 | 100.0 | 6 | 30 | 76 | 119 | 5 |
| 2 | c100 | 118102 | 5905.1 | 100.0 | 8 | 70 | 123 | 151 | 7 |
| 3 | c200 | 323708 | 6474.2 | 100.0 | 16 | 110 | 160 | 202 | 16 |
| 4 | c400 | 341203 | 6824.1 | 100.0 | 42 | 165 | 225 | 396 | 41 |
| 5 | c800 | 350641 | 7012.8 | 100.0 | 101 | 263 | 355 | 480 | 100 |

