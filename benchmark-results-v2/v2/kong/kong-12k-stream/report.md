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
| kong | 6403.3 | 100.0 | 349 | 111 |

## kong

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 87342 | 4367.1 | 100.0 | 6 | 46 | 108 | 140 | 5 |
| 2 | c100 | 100869 | 5043.4 | 100.0 | 8 | 93 | 143 | 180 | 8 |
| 3 | c200 | 280589 | 5611.8 | 100.0 | 17 | 138 | 192 | 244 | 17 |
| 4 | c400 | 307146 | 6142.9 | 100.0 | 43 | 190 | 236 | 273 | 42 |
| 5 | c800 | 320167 | 6403.3 | 100.0 | 112 | 271 | 349 | 452 | 111 |

