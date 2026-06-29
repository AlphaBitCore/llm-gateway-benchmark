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
| nexus | 3850.0 | 100.0 | 458 | 413 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 58424 | 3894.9 | 100.0 | 13 | 19 | 29 | 50 | 11 |
| 2 | c100 | 57219 | 3814.6 | 100.0 | 26 | 33 | 40 | 50 | 24 |
| 3 | c200 | 57256 | 3817.1 | 100.0 | 52 | 61 | 67 | 74 | 50 |
| 4 | c400 | 57220 | 3814.7 | 100.0 | 102 | 122 | 134 | 144 | 101 |
| 5 | c800 | 175281 | 3895.1 | 100.0 | 203 | 222 | 244 | 251 | 202 |
| 6 | c1200 | 175688 | 3904.2 | 100.0 | 304 | 329 | 398 | 526 | 302 |
| 7 | c1600 | 173252 | 3850.0 | 100.0 | 413 | 441 | 458 | 470 | 413 |

