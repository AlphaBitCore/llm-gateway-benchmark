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
| litellm | 1521.9 | 100.0 | 1298 | 981 |

## litellm

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 22876 | 1525.1 | 100.0 | 29 | 130 | 136 | 265 | 29 |
| 2 | c100 | 23297 | 1553.1 | 100.0 | 59 | 141 | 146 | 314 | 59 |
| 3 | c200 | 23683 | 1578.9 | 100.0 | 122 | 169 | 183 | 409 | 122 |
| 4 | c400 | 23037 | 1535.8 | 100.0 | 253 | 278 | 511 | 551 | 253 |
| 5 | c800 | 67918 | 1509.3 | 100.0 | 505 | 772 | 801 | 829 | 505 |
| 6 | c1200 | 68317 | 1518.2 | 100.0 | 748 | 1026 | 1053 | 1069 | 748 |
| 7 | c1600 | 68486 | 1521.9 | 100.0 | 981 | 1274 | 1298 | 1323 | 981 |

