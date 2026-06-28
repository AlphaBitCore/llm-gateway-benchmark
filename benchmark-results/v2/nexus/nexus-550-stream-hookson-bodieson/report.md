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
| nexus | 2570.9 | 100.0 | 2286 | 462 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 37258 | 2483.9 | 100.0 | 15 | 52 | 78 | 114 | 7 |
| 2 | c100 | 37030 | 2468.7 | 100.0 | 23 | 138 | 218 | 318 | 12 |
| 3 | c200 | 38035 | 2535.7 | 100.0 | 41 | 261 | 372 | 543 | 24 |
| 4 | c400 | 37919 | 2527.9 | 100.0 | 62 | 555 | 702 | 928 | 38 |
| 5 | c800 | 113578 | 2524.0 | 100.0 | 180 | 1006 | 1307 | 1716 | 152 |
| 6 | c1200 | 114474 | 2543.9 | 100.0 | 254 | 1528 | 1962 | 2482 | 220 |
| 7 | c1600 | 115690 | 2570.9 | 100.0 | 480 | 1782 | 2286 | 2974 | 462 |

