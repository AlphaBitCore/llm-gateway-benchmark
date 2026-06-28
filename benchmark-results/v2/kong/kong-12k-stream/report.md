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
| kong | 6937.8 | 100.0 | 349 | 102 |

## kong

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 102915 | 5145.8 | 100.0 | 6 | 29 | 76 | 111 | 5 |
| 2 | c100 | 116236 | 5811.8 | 100.0 | 9 | 70 | 124 | 165 | 8 |
| 3 | c200 | 312030 | 6240.6 | 100.0 | 16 | 116 | 174 | 237 | 15 |
| 4 | c400 | 333740 | 6674.8 | 100.0 | 43 | 168 | 226 | 333 | 42 |
| 5 | c800 | 346889 | 6937.8 | 100.0 | 103 | 260 | 349 | 482 | 102 |

