# Benchmark report — `litellm-128-nonstream`

- profile: `nonstream-128`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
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
| litellm | 1108.0 | 100.0 | 2093 | 1380 |

## litellm

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 18360 | 1224.0 | 100.0 | 27 | 216 | 259 | 269 | 27 |
| 2 | c100 | 18587 | 1239.1 | 100.0 | 70 | 211 | 234 | 547 | 70 |
| 3 | c200 | 17531 | 1168.7 | 100.0 | 164 | 249 | 452 | 735 | 164 |
| 4 | c400 | 16799 | 1119.9 | 100.0 | 349 | 396 | 813 | 854 | 349 |
| 5 | c800 | 51362 | 1141.4 | 100.0 | 666 | 1110 | 1315 | 1389 | 666 |
| 6 | c1200 | 49542 | 1100.9 | 100.0 | 1026 | 1536 | 1675 | 1716 | 1026 |
| 7 | c1600 | 49861 | 1108.0 | 100.0 | 1380 | 1929 | 2093 | 2154 | 1380 |

