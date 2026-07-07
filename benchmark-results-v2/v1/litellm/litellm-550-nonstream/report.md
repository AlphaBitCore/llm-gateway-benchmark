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
| litellm | 1523.5 | 100.0 | 1307 | 985 |

## litellm

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 22942 | 1529.5 | 100.0 | 21 | 193 | 201 | 278 | 21 |
| 2 | c100 | 23531 | 1568.7 | 100.0 | 58 | 179 | 186 | 304 | 58 |
| 3 | c200 | 23811 | 1587.4 | 100.0 | 118 | 195 | 209 | 435 | 118 |
| 4 | c400 | 23099 | 1539.9 | 100.0 | 259 | 286 | 519 | 543 | 259 |
| 5 | c800 | 67738 | 1505.3 | 100.0 | 505 | 780 | 817 | 842 | 505 |
| 6 | c1200 | 68349 | 1518.9 | 100.0 | 743 | 1026 | 1069 | 1102 | 743 |
| 7 | c1600 | 68557 | 1523.5 | 100.0 | 985 | 1274 | 1307 | 1364 | 985 |

