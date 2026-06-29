# Benchmark report — `kong-550-stream`

- profile: `stream-550`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
- gateways: `kong`
- mock upstream: shared (id `chatcmpl-mock`); all gateways forward to it over the private subnet
- **comparison metric: per-gateway TTFT** — the shared mock's upstream latency
  is common to every gateway, so it cancels in the gateway-to-gateway TTFT delta.

## Generator health (data validity gate)

If any row is INVALID the load generator (not the gateway) was the bottleneck —
those numbers don't count; raise `ulimit -n` on the loadtest box and re-run.

| gateway | verdict |
|---------|---------|
| kong | OK (fd_limit=1048576) |

## Headline (peak stage)

| gateway | rps | ok% | lat_p99 ms | ttft_p95 ms |
|---------|----:|----:|-----------:|------------:|
| kong | 6400.5 | 100.0 | 973 | 172 |

## kong

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 68046 | 4536.4 | 100.0 | 4 | 54 | 106 | 137 | 3 |
| 2 | c100 | 77084 | 5138.9 | 100.0 | 7 | 91 | 138 | 186 | 5 |
| 3 | c200 | 85368 | 5691.2 | 100.0 | 14 | 130 | 172 | 208 | 13 |
| 4 | c400 | 90415 | 6027.7 | 100.0 | 44 | 197 | 275 | 339 | 42 |
| 5 | c800 | 279595 | 6213.2 | 100.0 | 100 | 364 | 511 | 731 | 97 |
| 6 | c1200 | 284105 | 6313.4 | 100.0 | 132 | 551 | 731 | 944 | 129 |
| 7 | c1600 | 288024 | 6400.5 | 100.0 | 174 | 768 | 973 | 1085 | 172 |

