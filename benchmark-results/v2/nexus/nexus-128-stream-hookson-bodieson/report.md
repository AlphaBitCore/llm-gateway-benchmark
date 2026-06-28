# Benchmark report — `nexus-128-stream-hookson-bodieson`

- profile: `stream-128`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `on`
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
| nexus | 6806.4 | 100.0 | 1001 | 96 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 104333 | 6955.5 | 100.0 | 6 | 16 | 24 | 36 | 5 |
| 2 | c100 | 100072 | 6671.5 | 100.0 | 10 | 47 | 87 | 136 | 8 |
| 3 | c200 | 102282 | 6818.8 | 100.0 | 15 | 114 | 190 | 284 | 13 |
| 4 | c400 | 103696 | 6913.1 | 100.0 | 23 | 230 | 341 | 488 | 21 |
| 5 | c800 | 306481 | 6810.7 | 100.0 | 46 | 431 | 596 | 858 | 44 |
| 6 | c1200 | 300265 | 6672.6 | 100.0 | 79 | 608 | 809 | 1038 | 76 |
| 7 | c1600 | 306288 | 6806.4 | 100.0 | 99 | 793 | 1001 | 1364 | 96 |

