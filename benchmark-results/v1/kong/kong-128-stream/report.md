# Benchmark report — `kong-128-stream`

- profile: `stream-128`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
- gateways: `kong`
- mock upstream: shared (id `chatcmpl-mock`); all gateways forward to it over the private subnet
- **comparison metric: per-gateway TTFT** — the shared mock's upstream latency
  is common to every gateway, so it cancels in the gateway-to-gateway TTFT delta.

## Generator health (data validity gate)

If any row is INVALID the load generator (not the gateway) was the bottleneck —
those numbers don't count; raise `ulimit -n` on the loadtest box and re-run.

| gateway | verdict |
|---------|---------|
| kong | OK (fd_limit=1048576) |

## Headline (peak stage)

| gateway | rps | ok% | lat_p99 ms | ttft_p95 ms |
|---------|----:|----:|-----------:|------------:|
| kong | 9803.9 | 100.0 | 674 | 108 |

## kong

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 99480 | 6632.0 | 100.0 | 3 | 32 | 81 | 126 | 3 |
| 2 | c100 | 113556 | 7570.4 | 100.0 | 5 | 63 | 114 | 150 | 4 |
| 3 | c200 | 127098 | 8473.2 | 100.0 | 8 | 101 | 150 | 182 | 8 |
| 4 | c400 | 136073 | 9071.5 | 100.0 | 23 | 144 | 197 | 261 | 22 |
| 5 | c800 | 426256 | 9472.4 | 100.0 | 63 | 245 | 345 | 454 | 62 |
| 6 | c1200 | 438387 | 9741.9 | 100.0 | 80 | 407 | 555 | 653 | 79 |
| 7 | c1600 | 441177 | 9803.9 | 100.0 | 109 | 511 | 674 | 817 | 108 |

