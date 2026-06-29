# Benchmark report — `nexus-550-nonstream-hookson-bodieson`

- profile: `nonstream-550`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `on`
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
| nexus | 23303.3 | 100.0 | 195 | 62 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 432717 | 28847.8 | 100.0 | 1 | 4 | 8 | 17 | 1 |
| 2 | c100 | 413897 | 27593.1 | 100.0 | 3 | 10 | 18 | 31 | 3 |
| 3 | c200 | 307699 | 20513.3 | 100.0 | 6 | 32 | 54 | 83 | 6 |
| 4 | c400 | 310550 | 20703.3 | 100.0 | 13 | 56 | 89 | 137 | 13 |
| 5 | c800 | 977755 | 21727.9 | 100.0 | 31 | 86 | 123 | 182 | 31 |
| 6 | c1200 | 963640 | 21414.2 | 100.0 | 49 | 118 | 165 | 245 | 49 |
| 7 | c1600 | 1048647 | 23303.3 | 100.0 | 62 | 132 | 195 | 308 | 62 |

