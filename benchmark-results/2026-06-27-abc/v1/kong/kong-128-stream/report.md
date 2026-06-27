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
| kong | 11823.9 | 100.0 | 575 | 98 |

## kong

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 127233 | 8482.2 | 100.0 | 3 | 23 | 70 | 108 | 2 |
| 2 | c100 | 138148 | 9209.9 | 100.0 | 3 | 56 | 107 | 146 | 2 |
| 3 | c200 | 160060 | 10670.7 | 100.0 | 5 | 82 | 126 | 173 | 4 |
| 4 | c400 | 170166 | 11344.4 | 100.0 | 16 | 120 | 175 | 246 | 15 |
| 5 | c800 | 522199 | 11604.4 | 100.0 | 38 | 244 | 441 | 588 | 37 |
| 6 | c1200 | 526646 | 11703.2 | 100.0 | 67 | 335 | 474 | 637 | 66 |
| 7 | c1600 | 532077 | 11823.9 | 100.0 | 99 | 421 | 575 | 686 | 98 |

