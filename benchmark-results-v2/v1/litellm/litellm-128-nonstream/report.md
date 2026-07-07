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
| litellm | 1542.2 | 100.0 | 1298 | 973 |

## litellm

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 23132 | 1542.1 | 100.0 | 21 | 203 | 212 | 235 | 21 |
| 2 | c100 | 23445 | 1563.0 | 100.0 | 56 | 199 | 207 | 450 | 56 |
| 3 | c200 | 23770 | 1584.7 | 100.0 | 119 | 211 | 219 | 480 | 119 |
| 4 | c400 | 23116 | 1541.1 | 100.0 | 249 | 296 | 509 | 563 | 249 |
| 5 | c800 | 68087 | 1513.0 | 100.0 | 493 | 764 | 809 | 842 | 493 |
| 6 | c1200 | 68883 | 1530.7 | 100.0 | 735 | 1018 | 1053 | 1085 | 735 |
| 7 | c1600 | 69397 | 1542.2 | 100.0 | 973 | 1266 | 1298 | 1331 | 973 |

