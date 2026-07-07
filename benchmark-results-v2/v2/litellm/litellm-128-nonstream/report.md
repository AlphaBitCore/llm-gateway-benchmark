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
| litellm | 1542.3 | 100.0 | 1307 | 981 |

## litellm

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 23323 | 1554.9 | 100.0 | 30 | 58 | 62 | 271 | 30 |
| 2 | c100 | 23586 | 1572.4 | 100.0 | 60 | 104 | 107 | 308 | 60 |
| 3 | c200 | 23759 | 1583.9 | 100.0 | 128 | 151 | 169 | 386 | 128 |
| 4 | c400 | 23146 | 1543.1 | 100.0 | 251 | 273 | 509 | 530 | 251 |
| 5 | c800 | 68182 | 1515.2 | 100.0 | 503 | 772 | 809 | 829 | 503 |
| 6 | c1200 | 68874 | 1530.5 | 100.0 | 748 | 1030 | 1061 | 1094 | 748 |
| 7 | c1600 | 69403 | 1542.3 | 100.0 | 981 | 1274 | 1307 | 1356 | 981 |

