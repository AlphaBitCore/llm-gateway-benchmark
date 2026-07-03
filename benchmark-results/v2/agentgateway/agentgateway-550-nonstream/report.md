# Benchmark report — `agentgateway-550-nonstream`

- profile: `nonstream-550`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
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
| agentgateway | 76421.3 | 100.0 | 42 | 18 |

## agentgateway

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 789123 | 52608.2 | 100.0 | 1 | 1 | 2 | 2 | 1 |
| 2 | c100 | 1054649 | 70309.9 | 100.0 | 1 | 3 | 4 | 6 | 1 |
| 3 | c200 | 1295329 | 86355.3 | 100.0 | 2 | 6 | 9 | 13 | 2 |
| 4 | c400 | 1353265 | 90217.7 | 100.0 | 4 | 9 | 13 | 20 | 4 |
| 5 | c800 | 3951087 | 87801.9 | 100.0 | 8 | 17 | 22 | 29 | 8 |
| 6 | c1200 | 3788685 | 84193.0 | 100.0 | 13 | 26 | 33 | 41 | 13 |
| 7 | c1600 | 3438959 | 76421.3 | 100.0 | 18 | 34 | 42 | 57 | 18 |

