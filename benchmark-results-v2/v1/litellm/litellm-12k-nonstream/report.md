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
| litellm | 1421.9 | 100.0 | 854 | 547 |

## litellm

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 27540 | 1377.0 | 100.0 | 21 | 160 | 169 | 314 | 21 |
| 2 | c100 | 29050 | 1452.5 | 100.0 | 62 | 156 | 162 | 396 | 62 |
| 3 | c200 | 72834 | 1456.7 | 100.0 | 130 | 195 | 207 | 443 | 130 |
| 4 | c400 | 72646 | 1452.9 | 100.0 | 263 | 321 | 530 | 580 | 263 |
| 5 | c800 | 71093 | 1421.9 | 100.0 | 547 | 825 | 854 | 879 | 547 |

