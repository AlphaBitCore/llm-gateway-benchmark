# Benchmark report — `nexus-12k-stream-hookson-bodieson`

- profile: `stream`  ·  stages: `50:30s,100:30s,200:60s,400:60s,800:60s`  ·  nexus hooks: `on`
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
| nexus | 6330.3 | 100.0 | 191 | 123 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 127242 | 6362.1 | 100.0 | 7 | 16 | 23 | 35 | 7 |
| 2 | c100 | 128441 | 6422.1 | 100.0 | 13 | 35 | 54 | 85 | 13 |
| 3 | c200 | 318881 | 6377.6 | 100.0 | 26 | 79 | 119 | 173 | 26 |
| 4 | c400 | 310389 | 6207.8 | 100.0 | 61 | 103 | 139 | 209 | 61 |
| 5 | c800 | 316513 | 6330.3 | 100.0 | 124 | 165 | 191 | 239 | 123 |

