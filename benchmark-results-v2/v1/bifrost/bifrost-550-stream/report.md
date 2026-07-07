# Benchmark report — `bifrost-550-stream`

- profile: `stream-550`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
- gateways: `bifrost`
- mock upstream: shared (id `chatcmpl-mock`); all gateways forward to it over the private subnet
- **comparison metric: per-gateway TTFT** — the shared mock's upstream latency
  is common to every gateway, so it cancels in the gateway-to-gateway TTFT delta.

## Generator health (data validity gate)

If any row is INVALID the load generator (not the gateway) was the bottleneck —
those numbers don't count; raise `ulimit -n` on the loadtest box and re-run.

| gateway | verdict |
|---------|---------|
| bifrost | OK (fd_limit=1048576) |

## Headline (peak stage)

| gateway | rps | ok% | lat_p99 ms | ttft_p95 ms |
|---------|----:|----:|-----------:|------------:|
| bifrost | 1209.0 | 100.0 | 5194 | 600 |

## bifrost

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 18539 | 1235.9 | 100.0 | 29 | 107 | 152 | 207 | 21 |
| 2 | c100 | 18124 | 1208.3 | 100.0 | 57 | 221 | 308 | 411 | 40 |
| 3 | c200 | 17794 | 1186.3 | 100.0 | 133 | 464 | 641 | 854 | 88 |
| 4 | c400 | 18010 | 1200.7 | 100.0 | 290 | 936 | 1257 | 1724 | 206 |
| 5 | c800 | 54286 | 1206.4 | 100.0 | 523 | 1905 | 2564 | 3432 | 355 |
| 6 | c1200 | 54279 | 1206.2 | 100.0 | 735 | 2810 | 3777 | 5030 | 507 |
| 7 | c1600 | 54407 | 1209.0 | 100.0 | 874 | 3891 | 5194 | 6636 | 600 |

