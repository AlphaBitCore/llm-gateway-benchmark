# Benchmark report — `litellm-12k-stream`

- profile: `stream`  ·  stages: `50:30s,100:30s,200:60s,400:60s,800:60s`  ·  nexus hooks: `off`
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
| litellm | 183.1 | 100.0 | 5325 | 4342 |

## litellm

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 4017 | 200.8 | 100.0 | 82 | 1364 | 1716 | 1790 | 82 |
| 2 | c100 | 4024 | 201.2 | 100.0 | 378 | 1552 | 1888 | 2204 | 378 |
| 3 | c200 | 9262 | 185.2 | 100.0 | 903 | 2335 | 2712 | 3105 | 903 |
| 4 | c400 | 9192 | 183.8 | 100.0 | 2028 | 3416 | 3858 | 4039 | 2028 |
| 5 | c800 | 9156 | 183.1 | 100.0 | 4342 | 5030 | 5325 | 5587 | 4342 |

