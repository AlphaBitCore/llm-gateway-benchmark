# Benchmark report — `agentgateway-12k-nonstream`

- profile: `nonstream`  ·  stages: `50:30s,100:30s,200:60s,400:60s,800:60s`  ·  nexus hooks: `off`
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
| agentgateway | 19688.2 | 100.0 | 439 | 3 |

## agentgateway

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 279594 | 13979.7 | 100.0 | 3 | 8 | 10 | 14 | 3 |
| 2 | c100 | 313861 | 15693.0 | 100.0 | 3 | 20 | 30 | 43 | 3 |
| 3 | c200 | 870507 | 17410.1 | 100.0 | 2 | 52 | 80 | 118 | 2 |
| 4 | c400 | 948429 | 18968.6 | 100.0 | 2 | 97 | 184 | 323 | 2 |
| 5 | c800 | 984409 | 19688.2 | 100.0 | 3 | 235 | 439 | 694 | 3 |

