# Benchmark report — `agentgateway-128-stream`

- profile: `stream-128`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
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
| agentgateway | 12321.2 | 100.0 | 325 | 14 |

## agentgateway

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 201124 | 13408.3 | 100.0 | 4 | 6 | 8 | 10 | 2 |
| 2 | c100 | 226470 | 15098.0 | 100.0 | 6 | 12 | 15 | 19 | 3 |
| 3 | c200 | 219724 | 14648.3 | 100.0 | 13 | 26 | 34 | 43 | 4 |
| 4 | c400 | 216038 | 14402.5 | 100.0 | 24 | 58 | 77 | 100 | 5 |
| 5 | c800 | 613121 | 13624.9 | 100.0 | 51 | 127 | 166 | 238 | 9 |
| 6 | c1200 | 592289 | 13162.0 | 100.0 | 82 | 191 | 241 | 312 | 12 |
| 7 | c1600 | 554455 | 12321.2 | 100.0 | 120 | 258 | 325 | 846 | 14 |

