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
| agentgateway | 11269.4 | 100.0 | 353 | 15 |

## agentgateway

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 220472 | 14698.1 | 100.0 | 3 | 6 | 7 | 8 | 2 |
| 2 | c100 | 242569 | 16171.3 | 100.0 | 6 | 11 | 13 | 16 | 3 |
| 3 | c200 | 215087 | 14339.1 | 100.0 | 13 | 27 | 35 | 46 | 4 |
| 4 | c400 | 213771 | 14251.4 | 100.0 | 24 | 60 | 79 | 108 | 5 |
| 5 | c800 | 593126 | 13180.6 | 100.0 | 53 | 130 | 177 | 423 | 10 |
| 6 | c1200 | 564736 | 12549.7 | 100.0 | 84 | 195 | 263 | 1356 | 13 |
| 7 | c1600 | 507121 | 11269.4 | 100.0 | 122 | 265 | 353 | 2400 | 15 |

