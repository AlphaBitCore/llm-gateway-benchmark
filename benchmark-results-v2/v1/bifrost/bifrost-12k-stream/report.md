# Benchmark report — `bifrost-12k-stream`

- profile: `stream`  ·  stages: `50:30s,100:30s,200:60s,400:60s,800:60s`  ·  nexus hooks: `off`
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
| bifrost | 1288.3 | 100.0 | 3367 | 249 |

## bifrost

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 27897 | 1394.8 | 100.0 | 33 | 68 | 112 | 148 | 28 |
| 2 | c100 | 27702 | 1385.1 | 100.0 | 61 | 177 | 284 | 359 | 55 |
| 3 | c200 | 67105 | 1342.1 | 100.0 | 100 | 493 | 698 | 1026 | 89 |
| 4 | c400 | 65610 | 1312.2 | 100.0 | 144 | 1085 | 1462 | 2220 | 126 |
| 5 | c800 | 64416 | 1288.3 | 100.0 | 284 | 2187 | 3367 | 5063 | 249 |

