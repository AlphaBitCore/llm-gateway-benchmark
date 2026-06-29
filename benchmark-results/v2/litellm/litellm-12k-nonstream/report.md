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
| litellm | 1095.9 | 100.0 | 1233 | 694 |

## litellm

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 20894 | 1044.7 | 100.0 | 26 | 288 | 327 | 735 | 26 |
| 2 | c100 | 22737 | 1136.8 | 100.0 | 70 | 294 | 337 | 739 | 70 |
| 3 | c200 | 55127 | 1102.5 | 100.0 | 166 | 339 | 431 | 829 | 166 |
| 4 | c400 | 54148 | 1083.0 | 100.0 | 353 | 474 | 813 | 969 | 353 |
| 5 | c800 | 54795 | 1095.9 | 100.0 | 694 | 1135 | 1233 | 1397 | 694 |

