# Benchmark report — `agentgateway-12k-stream`

- profile: `stream`  ·  stages: `50:30s,100:30s,200:60s,400:60s,800:60s`  ·  nexus hooks: `off`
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
| agentgateway | 11322.0 | 100.0 | 312 | 19 |

## agentgateway

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 209405 | 10470.2 | 100.0 | 4 | 9 | 13 | 17 | 3 |
| 2 | c100 | 236049 | 11802.5 | 100.0 | 5 | 24 | 35 | 55 | 4 |
| 3 | c200 | 640143 | 12802.9 | 100.0 | 5 | 62 | 96 | 144 | 4 |
| 4 | c400 | 668200 | 13364.0 | 100.0 | 7 | 117 | 216 | 380 | 5 |
| 5 | c800 | 566100 | 11322.0 | 100.0 | 49 | 183 | 312 | 3383 | 19 |

