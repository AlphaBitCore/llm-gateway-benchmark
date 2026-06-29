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
| litellm | 1128.5 | 100.0 | 1978 | 1356 |

## litellm

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 16546 | 1103.1 | 100.0 | 30 | 245 | 278 | 298 | 30 |
| 2 | c100 | 15899 | 1059.9 | 100.0 | 87 | 258 | 294 | 600 | 87 |
| 3 | c200 | 18560 | 1237.3 | 100.0 | 150 | 216 | 388 | 813 | 150 |
| 4 | c400 | 18190 | 1212.7 | 100.0 | 308 | 415 | 702 | 1014 | 308 |
| 5 | c800 | 49033 | 1089.6 | 100.0 | 694 | 1151 | 1282 | 1380 | 694 |
| 6 | c1200 | 50545 | 1123.2 | 100.0 | 1042 | 1602 | 1733 | 1774 | 1042 |
| 7 | c1600 | 50784 | 1128.5 | 100.0 | 1356 | 1847 | 1978 | 2077 | 1356 |

