# Benchmark report — `tensorzero-12k-nonstream`

- profile: `nonstream`  ·  stages: `50:30s,100:30s,200:60s,400:60s,800:60s`  ·  nexus hooks: `off`
- gateways: `tensorzero`
- mock upstream: shared (id `chatcmpl-mock`); all gateways forward to it over the private subnet
- **comparison metric: per-gateway TTFT** — the shared mock's upstream latency
  is common to every gateway, so it cancels in the gateway-to-gateway TTFT delta.

## Generator health (data validity gate)

If any row is INVALID the load generator (not the gateway) was the bottleneck —
those numbers don't count; raise `ulimit -n` on the loadtest box and re-run.

| gateway | verdict |
|---------|---------|
| tensorzero | OK (fd_limit=1048576) |

## Headline (peak stage)

| gateway | rps | ok% | lat_p99 ms | ttft_p95 ms |
|---------|----:|----:|-----------:|------------:|
| tensorzero | 8705.7 | 58.3 | 262 | 67 |

## tensorzero

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 139983 | 6999.1 | 100.0 | 3 | 47 | 57 | 63 | 3 |
| 2 | c100 | 284974 | 14248.7 | 34.1 | 1 | 16 | 59 | 144 | 8 |
| 3 | c200 | 532759 | 10655.2 | 63.2 | 13 | 62 | 97 | 265 | 17 |
| 4 | c400 | 538581 | 10771.6 | 40.6 | 3 | 73 | 118 | 402 | 31 |
| 5 | c800 | 435286 | 8705.7 | 58.3 | 46 | 141 | 262 | 21168 | 67 |

