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
| litellm | 183.9 | 100.0 | 4964 | 4342 |

## litellm

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 3944 | 197.2 | 100.0 | 161 | 1053 | 1438 | 1724 | 160 |
| 2 | c100 | 4056 | 202.8 | 100.0 | 370 | 1380 | 1757 | 1954 | 370 |
| 3 | c200 | 9262 | 185.2 | 100.0 | 1014 | 1872 | 2318 | 2417 | 1014 |
| 4 | c400 | 9596 | 191.9 | 100.0 | 2036 | 2826 | 3219 | 3367 | 2036 |
| 5 | c800 | 9194 | 183.9 | 100.0 | 4342 | 4801 | 4964 | 5620 | 4342 |

