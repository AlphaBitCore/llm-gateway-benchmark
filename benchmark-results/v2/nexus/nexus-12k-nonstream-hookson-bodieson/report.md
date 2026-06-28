# Benchmark report — `nexus-12k-nonstream-hookson-bodieson`

- profile: `nonstream`  ·  stages: `50:30s,100:30s,200:60s,400:60s,800:60s`  ·  nexus hooks: `on`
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
| nexus | 5893.7 | 100.0 | 298 | 131 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 175895 | 8794.8 | 100.0 | 5 | 12 | 17 | 28 | 5 |
| 2 | c100 | 175733 | 8786.6 | 100.0 | 10 | 24 | 34 | 57 | 10 |
| 3 | c200 | 259610 | 5192.2 | 100.0 | 33 | 89 | 126 | 188 | 33 |
| 4 | c400 | 289429 | 5788.6 | 100.0 | 63 | 132 | 178 | 255 | 63 |
| 5 | c800 | 294686 | 5893.7 | 100.0 | 131 | 223 | 298 | 380 | 131 |

