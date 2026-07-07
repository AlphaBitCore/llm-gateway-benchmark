# Benchmark report — `litellm-128-stream`

- profile: `stream-128`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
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
| litellm | 181.8 | 100.0 | 10387 | 8684 |

## litellm

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 2869 | 191.3 | 100.0 | 166 | 1053 | 1315 | 1339 | 166 |
| 2 | c100 | 2847 | 189.8 | 100.0 | 409 | 1602 | 1888 | 1913 | 409 |
| 3 | c200 | 2814 | 187.6 | 100.0 | 989 | 1929 | 2204 | 2230 | 989 |
| 4 | c400 | 2754 | 183.6 | 100.0 | 2105 | 2400 | 2679 | 2679 | 2105 |
| 5 | c800 | 8218 | 182.6 | 100.0 | 4342 | 4637 | 4768 | 4964 | 4342 |
| 6 | c1200 | 8245 | 183.2 | 100.0 | 6570 | 6832 | 6963 | 7225 | 6570 |
| 7 | c1600 | 8181 | 181.8 | 100.0 | 8684 | 9470 | 10387 | 10781 | 8684 |

