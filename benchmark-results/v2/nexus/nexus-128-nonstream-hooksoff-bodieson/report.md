# Benchmark report — `nexus-128-nonstream-hooksoff-bodieson`

- profile: `nonstream-128`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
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
| nexus | 37179.2 | 100.0 | 129 | 41 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 664105 | 44273.7 | 100.0 | 1 | 2 | 5 | 13 | 1 |
| 2 | c100 | 428302 | 28553.5 | 100.0 | 2 | 13 | 24 | 43 | 2 |
| 3 | c200 | 537871 | 35858.1 | 100.0 | 3 | 19 | 35 | 64 | 3 |
| 4 | c400 | 566125 | 37741.7 | 100.0 | 7 | 32 | 55 | 89 | 7 |
| 5 | c800 | 1529678 | 33992.8 | 100.0 | 19 | 58 | 89 | 152 | 19 |
| 6 | c1200 | 1840081 | 40890.7 | 100.0 | 25 | 62 | 94 | 155 | 25 |
| 7 | c1600 | 1673064 | 37179.2 | 100.0 | 41 | 80 | 129 | 221 | 41 |

