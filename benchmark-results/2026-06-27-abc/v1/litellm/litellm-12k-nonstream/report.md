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
| litellm | 1431.3 | 100.0 | 846 | 530 |

## litellm

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 26882 | 1344.1 | 100.0 | 12 | 263 | 275 | 501 | 12 |
| 2 | c100 | 28899 | 1445.0 | 100.0 | 35 | 246 | 259 | 507 | 35 |
| 3 | c200 | 72593 | 1451.9 | 100.0 | 109 | 262 | 339 | 517 | 109 |
| 4 | c400 | 72253 | 1445.1 | 100.0 | 261 | 374 | 526 | 637 | 261 |
| 5 | c800 | 71564 | 1431.3 | 100.0 | 530 | 801 | 846 | 883 | 530 |

