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
| nexus | 5695.5 | 100.0 | 304 | 137 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 173159 | 8658.0 | 100.0 | 5 | 12 | 17 | 26 | 5 |
| 2 | c100 | 167912 | 8395.6 | 100.0 | 10 | 25 | 37 | 60 | 10 |
| 3 | c200 | 261081 | 5221.6 | 100.0 | 32 | 90 | 128 | 190 | 32 |
| 4 | c400 | 292639 | 5852.8 | 100.0 | 62 | 130 | 176 | 240 | 62 |
| 5 | c800 | 284777 | 5695.5 | 100.0 | 137 | 227 | 304 | 380 | 137 |

