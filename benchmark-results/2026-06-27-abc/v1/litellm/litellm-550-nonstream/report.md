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
| litellm | 1516.3 | 100.0 | 1298 | 993 |

## litellm

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 23146 | 1543.1 | 100.0 | 30 | 81 | 84 | 98 | 30 |
| 2 | c100 | 23277 | 1551.8 | 100.0 | 62 | 100 | 104 | 290 | 62 |
| 3 | c200 | 23690 | 1579.3 | 100.0 | 121 | 156 | 168 | 380 | 121 |
| 4 | c400 | 23106 | 1540.4 | 100.0 | 253 | 269 | 503 | 521 | 253 |
| 5 | c800 | 68226 | 1516.1 | 100.0 | 499 | 756 | 788 | 809 | 499 |
| 6 | c1200 | 68088 | 1513.1 | 100.0 | 748 | 1022 | 1053 | 1069 | 748 |
| 7 | c1600 | 68235 | 1516.3 | 100.0 | 993 | 1274 | 1298 | 1331 | 993 |

