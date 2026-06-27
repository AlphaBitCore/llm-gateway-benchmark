# Benchmark report — `portkey-128-stream`

- profile: `stream-128`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
- gateways: `portkey`
- mock upstream: shared (id `chatcmpl-mock`); all gateways forward to it over the private subnet
- **comparison metric: per-gateway TTFT** — the shared mock's upstream latency
  is common to every gateway, so it cancels in the gateway-to-gateway TTFT delta.

## Generator health (data validity gate)

If any row is INVALID the load generator (not the gateway) was the bottleneck —
those numbers don't count; raise `ulimit -n` on the loadtest box and re-run.

| gateway | verdict |
|---------|---------|
| portkey | OK (fd_limit=1048576) |

## Headline (peak stage)

| gateway | rps | ok% | lat_p99 ms | ttft_p95 ms |
|---------|----:|----:|-----------:|------------:|
| portkey | 4230.0 | 100.0 | 431 | 396 |

## portkey

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 25418 | 1694.5 | 100.0 | 29 | 32 | 35 | 48 | 29 |
| 2 | c100 | 48439 | 3229.3 | 100.0 | 30 | 36 | 42 | 55 | 30 |
| 3 | c200 | 62450 | 4163.3 | 100.0 | 47 | 63 | 75 | 120 | 46 |
| 4 | c400 | 62153 | 4143.5 | 100.0 | 98 | 115 | 127 | 175 | 98 |
| 5 | c800 | 188008 | 4178.0 | 100.0 | 198 | 218 | 230 | 278 | 198 |
| 6 | c1200 | 188984 | 4199.6 | 100.0 | 298 | 318 | 329 | 372 | 298 |
| 7 | c1600 | 190348 | 4230.0 | 100.0 | 396 | 419 | 431 | 472 | 396 |

