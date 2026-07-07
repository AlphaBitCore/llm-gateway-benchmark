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
| nexus | 40639.9 | 100.0 | 127 | 34 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 672238 | 44815.9 | 100.0 | 1 | 2 | 6 | 14 | 1 |
| 2 | c100 | 692344 | 46156.3 | 100.0 | 2 | 6 | 12 | 25 | 2 |
| 3 | c200 | 664121 | 44274.7 | 100.0 | 3 | 13 | 26 | 54 | 3 |
| 4 | c400 | 684050 | 45603.3 | 100.0 | 6 | 25 | 40 | 77 | 6 |
| 5 | c800 | 2002068 | 44490.4 | 100.0 | 15 | 43 | 65 | 104 | 15 |
| 6 | c1200 | 1904074 | 42312.8 | 100.0 | 24 | 63 | 94 | 142 | 24 |
| 7 | c1600 | 1828794 | 40639.9 | 100.0 | 34 | 85 | 127 | 205 | 34 |

