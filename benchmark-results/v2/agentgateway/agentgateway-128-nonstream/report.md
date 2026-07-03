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
| agentgateway | 88548.9 | 100.0 | 40 | 17 |

## agentgateway

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 934891 | 62326.1 | 100.0 | 1 | 1 | 1 | 2 | 1 |
| 2 | c100 | 1299490 | 86632.7 | 100.0 | 1 | 2 | 3 | 3 | 1 |
| 3 | c200 | 1449516 | 96634.4 | 100.0 | 2 | 4 | 4 | 6 | 2 |
| 4 | c400 | 1435510 | 95700.7 | 100.0 | 4 | 7 | 8 | 10 | 4 |
| 5 | c800 | 4171541 | 92700.9 | 100.0 | 8 | 16 | 20 | 25 | 8 |
| 6 | c1200 | 4069322 | 90429.4 | 100.0 | 12 | 25 | 31 | 38 | 12 |
| 7 | c1600 | 3984700 | 88548.9 | 100.0 | 17 | 33 | 40 | 46 | 17 |

