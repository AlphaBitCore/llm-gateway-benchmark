# Benchmark report — `agentgateway-550-stream`

- profile: `stream-550`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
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
| agentgateway | 6381.8 | 100.0 | 1184 | 15 |

## agentgateway

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 140423 | 9361.5 | 100.0 | 5 | 9 | 11 | 13 | 2 |
| 2 | c100 | 127291 | 8486.1 | 100.0 | 11 | 23 | 30 | 39 | 3 |
| 3 | c200 | 120848 | 8056.5 | 100.0 | 21 | 56 | 77 | 100 | 3 |
| 4 | c400 | 117825 | 7855.0 | 100.0 | 42 | 121 | 161 | 217 | 5 |
| 5 | c800 | 332185 | 7381.9 | 100.0 | 91 | 249 | 337 | 858 | 9 |
| 6 | c1200 | 324088 | 7202.0 | 100.0 | 148 | 357 | 474 | 748 | 12 |
| 7 | c1600 | 287180 | 6381.8 | 100.0 | 219 | 474 | 1184 | 3252 | 15 |

