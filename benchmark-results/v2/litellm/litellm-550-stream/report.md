# Benchmark report — `litellm-550-stream`

- profile: `stream-550`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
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
| litellm | 88.7 | 100.0 | 20251 | 15827 |

## litellm

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 1432 | 95.5 | 100.0 | 462 | 1380 | 1733 | 1905 | 462 |
| 2 | c100 | 1421 | 94.7 | 100.0 | 805 | 2941 | 3465 | 3578 | 801 |
| 3 | c200 | 1377 | 91.8 | 100.0 | 1790 | 4571 | 5751 | 6100 | 1790 |
| 4 | c400 | 1349 | 89.9 | 100.0 | 4153 | 7258 | 8487 | 9249 | 4153 |
| 5 | c800 | 4089 | 90.9 | 100.0 | 8618 | 10912 | 12288 | 13664 | 8618 |
| 6 | c1200 | 4039 | 89.8 | 100.0 | 13009 | 14516 | 15303 | 17498 | 13009 |
| 7 | c1600 | 3991 | 88.7 | 100.0 | 15827 | 18940 | 20251 | 21823 | 15827 |

