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
| litellm | 1525.1 | 100.0 | 1290 | 985 |

## litellm

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 22518 | 1501.2 | 100.0 | 21 | 231 | 241 | 484 | 21 |
| 2 | c100 | 22975 | 1531.7 | 100.0 | 52 | 225 | 239 | 478 | 52 |
| 3 | c200 | 23205 | 1547.0 | 100.0 | 117 | 252 | 349 | 490 | 117 |
| 4 | c400 | 23505 | 1567.0 | 100.0 | 243 | 325 | 501 | 567 | 243 |
| 5 | c800 | 68693 | 1526.5 | 100.0 | 501 | 756 | 805 | 834 | 501 |
| 6 | c1200 | 68472 | 1521.6 | 100.0 | 748 | 1022 | 1061 | 1077 | 748 |
| 7 | c1600 | 68631 | 1525.1 | 100.0 | 985 | 1266 | 1290 | 1307 | 985 |

