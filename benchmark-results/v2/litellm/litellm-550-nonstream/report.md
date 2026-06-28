# Benchmark report — `litellm-550-nonstream`

- profile: `nonstream-550`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
- gateways: `litellm`
- mock upstream: shared (id `chatcmpl-mock`); all gateways forward to it over the private subnet
- **comparison metric: per-gateway TTFT** — the shared mock's upstream latency
  is common to every gateway, so it cancels in the gateway-to-gateway TTFT delta.

## Generator health (data validity gate)

If any row is INVALID the load generator (not the gateway) was the bottleneck —
those numbers don't count; raise `ulimit -n` on the loadtest box and re-run.

| gateway | verdict |
|---------|---------|
| litellm | OK (fd_limit=1048576) |

## Headline (peak stage)

| gateway | rps | ok% | lat_p99 ms | ttft_p95 ms |
|---------|----:|----:|-----------:|------------:|
| litellm | 1513.5 | 100.0 | 1307 | 997 |

## litellm

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 23039 | 1535.9 | 100.0 | 31 | 62 | 64 | 76 | 31 |
| 2 | c100 | 23490 | 1566.0 | 100.0 | 68 | 86 | 88 | 304 | 68 |
| 3 | c200 | 23872 | 1591.5 | 100.0 | 120 | 164 | 172 | 384 | 120 |
| 4 | c400 | 23138 | 1542.5 | 100.0 | 261 | 280 | 509 | 530 | 261 |
| 5 | c800 | 68177 | 1515.0 | 100.0 | 507 | 764 | 793 | 809 | 507 |
| 6 | c1200 | 68271 | 1517.1 | 100.0 | 752 | 1022 | 1047 | 1069 | 752 |
| 7 | c1600 | 68109 | 1513.5 | 100.0 | 997 | 1282 | 1307 | 1339 | 997 |

