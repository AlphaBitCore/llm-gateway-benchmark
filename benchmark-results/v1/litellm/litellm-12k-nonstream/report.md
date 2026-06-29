# Benchmark report — `litellm-12k-nonstream`

- profile: `nonstream`  ·  stages: `50:30s,100:30s,200:60s,400:60s,800:60s`  ·  nexus hooks: `off`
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
| litellm | 1054.0 | 100.0 | 1307 | 719 |

## litellm

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 20673 | 1033.7 | 100.0 | 28 | 257 | 339 | 359 | 28 |
| 2 | c100 | 22920 | 1146.0 | 100.0 | 76 | 252 | 304 | 645 | 75 |
| 3 | c200 | 54954 | 1099.1 | 100.0 | 172 | 282 | 359 | 715 | 172 |
| 4 | c400 | 54530 | 1090.6 | 100.0 | 357 | 450 | 805 | 940 | 357 |
| 5 | c800 | 52699 | 1054.0 | 100.0 | 719 | 1159 | 1307 | 1413 | 719 |

