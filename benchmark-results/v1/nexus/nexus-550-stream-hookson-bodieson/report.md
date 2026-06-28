# Benchmark report — `nexus-550-stream-hookson-bodieson`

- profile: `stream-550`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `on`
- gateways: `nexus`
- mock upstream: shared (id `chatcmpl-mock`); all gateways forward to it over the private subnet
- **comparison metric: per-gateway TTFT** — the shared mock's upstream latency
  is common to every gateway, so it cancels in the gateway-to-gateway TTFT delta.

## Generator health (data validity gate)

If any row is INVALID the load generator (not the gateway) was the bottleneck —
those numbers don't count; raise `ulimit -n` on the loadtest box and re-run.

| gateway | verdict |
|---------|---------|
| nexus | OK (fd_limit=1048576) |

## Headline (peak stage)

| gateway | rps | ok% | lat_p99 ms | ttft_p95 ms |
|---------|----:|----:|-----------:|------------:|
| nexus | 2556.3 | 100.0 | 2335 | 437 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 37001 | 2466.7 | 100.0 | 15 | 53 | 81 | 117 | 7 |
| 2 | c100 | 36816 | 2454.4 | 100.0 | 22 | 141 | 219 | 333 | 12 |
| 3 | c200 | 37628 | 2508.5 | 100.0 | 40 | 267 | 384 | 539 | 21 |
| 4 | c400 | 37754 | 2516.9 | 100.0 | 78 | 526 | 674 | 899 | 54 |
| 5 | c800 | 115117 | 2558.2 | 100.0 | 137 | 1030 | 1266 | 1593 | 111 |
| 6 | c1200 | 114055 | 2534.6 | 100.0 | 282 | 1487 | 1937 | 2449 | 248 |
| 7 | c1600 | 115032 | 2556.3 | 100.0 | 462 | 1896 | 2335 | 3072 | 437 |

