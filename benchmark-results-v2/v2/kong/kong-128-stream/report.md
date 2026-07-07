# Benchmark report — `kong-128-stream`

- profile: `stream-128`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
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
| kong | 8682.9 | 100.0 | 715 | 136 |

## kong

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 79682 | 5312.1 | 100.0 | 3 | 49 | 105 | 133 | 3 |
| 2 | c100 | 94095 | 6273.0 | 100.0 | 5 | 89 | 133 | 163 | 4 |
| 3 | c200 | 105478 | 7031.9 | 100.0 | 9 | 126 | 169 | 218 | 8 |
| 4 | c400 | 117689 | 7845.9 | 100.0 | 25 | 173 | 216 | 262 | 24 |
| 5 | c800 | 374217 | 8315.9 | 100.0 | 77 | 263 | 339 | 409 | 76 |
| 6 | c1200 | 383645 | 8525.4 | 100.0 | 103 | 441 | 629 | 756 | 102 |
| 7 | c1600 | 390732 | 8682.9 | 100.0 | 137 | 563 | 715 | 809 | 136 |

