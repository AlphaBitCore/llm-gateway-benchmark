# Benchmark report — `bifrost-128-stream`

- profile: `stream-128`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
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
| bifrost | 3697.3 | 100.0 | 1798 | 193 |

## bifrost

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 55463 | 3697.5 | 100.0 | 10 | 38 | 54 | 72 | 8 |
| 2 | c100 | 55823 | 3721.5 | 100.0 | 18 | 80 | 118 | 165 | 15 |
| 3 | c200 | 56399 | 3759.9 | 100.0 | 32 | 166 | 235 | 357 | 28 |
| 4 | c400 | 55422 | 3694.8 | 100.0 | 70 | 329 | 456 | 633 | 63 |
| 5 | c800 | 166141 | 3692.0 | 100.0 | 112 | 678 | 932 | 1298 | 99 |
| 6 | c1200 | 164498 | 3655.5 | 100.0 | 184 | 993 | 1282 | 1741 | 160 |
| 7 | c1600 | 166378 | 3697.3 | 100.0 | 218 | 1348 | 1798 | 2531 | 193 |

