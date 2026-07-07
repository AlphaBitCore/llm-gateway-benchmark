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
| kong | 6436.6 | 100.0 | 351 | 107 |

## kong

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 89001 | 4450.1 | 100.0 | 6 | 41 | 102 | 137 | 5 |
| 2 | c100 | 100027 | 5001.4 | 100.0 | 8 | 93 | 146 | 181 | 8 |
| 3 | c200 | 280298 | 5606.0 | 100.0 | 16 | 142 | 190 | 258 | 15 |
| 4 | c400 | 306523 | 6130.5 | 100.0 | 44 | 190 | 241 | 355 | 44 |
| 5 | c800 | 321831 | 6436.6 | 100.0 | 108 | 273 | 351 | 427 | 107 |

