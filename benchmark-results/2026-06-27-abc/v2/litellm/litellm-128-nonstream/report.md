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
| litellm | 1526.4 | 100.0 | 1307 | 989 |

## litellm

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 22729 | 1515.3 | 100.0 | 20 | 228 | 237 | 472 | 20 |
| 2 | c100 | 23291 | 1552.7 | 100.0 | 52 | 220 | 226 | 482 | 52 |
| 3 | c200 | 23003 | 1533.5 | 100.0 | 123 | 245 | 339 | 509 | 123 |
| 4 | c400 | 23229 | 1548.6 | 100.0 | 248 | 316 | 497 | 559 | 248 |
| 5 | c800 | 68744 | 1527.6 | 100.0 | 507 | 768 | 797 | 817 | 507 |
| 6 | c1200 | 68667 | 1525.9 | 100.0 | 743 | 1018 | 1053 | 1077 | 743 |
| 7 | c1600 | 68687 | 1526.4 | 100.0 | 989 | 1274 | 1307 | 1331 | 989 |

