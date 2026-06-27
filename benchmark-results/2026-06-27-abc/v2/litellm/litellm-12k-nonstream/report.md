# Benchmark report — `litellm-12k-nonstream`

- profile: `nonstream`  ·  stages: `50:30s,100:30s,200:60s,400:60s,800:60s`  ·  nexus hooks: `off`
- gateways: `litellm`
- mock upstream: shared (id `chatcmpl-mock`); all gateways forward to it over the private subnet
- **comparison metric: per-gateway TTFT** — the shared mock's upstream latency
  is common to every gateway, so it cancels in the gateway-to-gateway TTFT delta.

## Generator health (data validity gate)

If any row is INVALID the load generator (not the gateway) was the bottleneck —
those numbers don't count; raise `ulimit -n` on the loadtest box and re-run.

| gateway | verdict |
|---------|---------|
| litellm | OK (fd_limit=1048576) |

## Headline (peak stage)

| gateway | rps | ok% | lat_p99 ms | ttft_p95 ms |
|---------|----:|----:|-----------:|------------:|
| litellm | 1432.1 | 100.0 | 838 | 535 |

## litellm

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 26983 | 1349.2 | 100.0 | 22 | 238 | 247 | 261 | 22 |
| 2 | c100 | 28526 | 1426.3 | 100.0 | 65 | 231 | 240 | 476 | 65 |
| 3 | c200 | 72862 | 1457.2 | 100.0 | 128 | 251 | 267 | 501 | 128 |
| 4 | c400 | 71900 | 1438.0 | 100.0 | 269 | 335 | 523 | 584 | 269 |
| 5 | c800 | 71607 | 1432.1 | 100.0 | 535 | 797 | 838 | 854 | 535 |

