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
| kong | 9824.9 | 100.0 | 182 | 73 |

## kong

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 145141 | 7257.1 | 100.0 | 6 | 15 | 26 | 53 | 6 |
| 2 | c100 | 166304 | 8315.2 | 100.0 | 11 | 22 | 42 | 75 | 11 |
| 3 | c200 | 444942 | 8898.8 | 100.0 | 20 | 37 | 78 | 110 | 20 |
| 4 | c400 | 477453 | 9549.1 | 100.0 | 37 | 72 | 120 | 191 | 37 |
| 5 | c800 | 491247 | 9824.9 | 100.0 | 74 | 142 | 182 | 331 | 73 |

