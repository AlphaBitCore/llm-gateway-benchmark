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
| litellm | 1428.4 | 100.0 | 838 | 535 |

## litellm

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 27392 | 1369.6 | 100.0 | 13 | 220 | 229 | 460 | 13 |
| 2 | c100 | 29061 | 1453.0 | 100.0 | 55 | 229 | 235 | 478 | 55 |
| 3 | c200 | 73023 | 1460.5 | 100.0 | 126 | 252 | 269 | 505 | 126 |
| 4 | c400 | 72087 | 1441.7 | 100.0 | 269 | 314 | 530 | 580 | 269 |
| 5 | c800 | 71418 | 1428.4 | 100.0 | 535 | 805 | 838 | 858 | 535 |

