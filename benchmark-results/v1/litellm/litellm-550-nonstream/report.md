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
| litellm | 1110.0 | 100.0 | 2105 | 1389 |

## litellm

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 17411 | 1160.7 | 100.0 | 35 | 113 | 139 | 149 | 35 |
| 2 | c100 | 15562 | 1037.5 | 100.0 | 84 | 158 | 168 | 551 | 84 |
| 3 | c200 | 17679 | 1178.6 | 100.0 | 162 | 216 | 232 | 621 | 162 |
| 4 | c400 | 18594 | 1239.6 | 100.0 | 312 | 366 | 686 | 788 | 312 |
| 5 | c800 | 50662 | 1125.8 | 100.0 | 662 | 1034 | 1331 | 1372 | 662 |
| 6 | c1200 | 50382 | 1119.6 | 100.0 | 1022 | 1585 | 1757 | 1847 | 1022 |
| 7 | c1600 | 49948 | 1110.0 | 100.0 | 1389 | 1954 | 2105 | 2236 | 1389 |

