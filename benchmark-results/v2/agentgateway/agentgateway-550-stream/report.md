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
| agentgateway | 6659.6 | 100.0 | 584 | 14 |

## agentgateway

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 142314 | 9487.6 | 100.0 | 5 | 9 | 10 | 13 | 2 |
| 2 | c100 | 130721 | 8714.7 | 100.0 | 10 | 22 | 28 | 38 | 3 |
| 3 | c200 | 121296 | 8086.4 | 100.0 | 21 | 55 | 74 | 92 | 3 |
| 4 | c400 | 121738 | 8115.9 | 100.0 | 40 | 118 | 163 | 219 | 5 |
| 5 | c800 | 333935 | 7420.8 | 100.0 | 90 | 245 | 333 | 989 | 8 |
| 6 | c1200 | 326522 | 7256.0 | 100.0 | 144 | 359 | 466 | 1061 | 12 |
| 7 | c1600 | 299680 | 6659.6 | 100.0 | 214 | 452 | 584 | 3498 | 14 |

