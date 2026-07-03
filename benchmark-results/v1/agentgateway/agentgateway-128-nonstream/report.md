# Benchmark report — `agentgateway-128-nonstream`

- profile: `nonstream-128`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
- gateways: `agentgateway`
- mock upstream: shared (id `chatcmpl-mock`); all gateways forward to it over the private subnet
- **comparison metric: per-gateway TTFT** — the shared mock's upstream latency
  is common to every gateway, so it cancels in the gateway-to-gateway TTFT delta.

## Generator health (data validity gate)

If any row is INVALID the load generator (not the gateway) was the bottleneck —
those numbers don't count; raise `ulimit -n` on the loadtest box and re-run.

| gateway | verdict |
|---------|---------|
| agentgateway | OK (fd_limit=1048576) |

## Headline (peak stage)

| gateway | rps | ok% | lat_p99 ms | ttft_p95 ms |
|---------|----:|----:|-----------:|------------:|
| agentgateway | 87912.0 | 100.0 | 40 | 17 |

## agentgateway

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 881693 | 58779.5 | 100.0 | 1 | 1 | 1 | 2 | 1 |
| 2 | c100 | 1289064 | 85937.6 | 100.0 | 1 | 2 | 3 | 3 | 1 |
| 3 | c200 | 1411849 | 94123.3 | 100.0 | 2 | 4 | 5 | 6 | 2 |
| 4 | c400 | 1488710 | 99247.3 | 100.0 | 4 | 7 | 8 | 10 | 4 |
| 5 | c800 | 4102894 | 91175.4 | 100.0 | 8 | 16 | 21 | 26 | 8 |
| 6 | c1200 | 4062376 | 90275.0 | 100.0 | 12 | 25 | 31 | 39 | 12 |
| 7 | c1600 | 3956039 | 87912.0 | 100.0 | 17 | 33 | 40 | 47 | 17 |

