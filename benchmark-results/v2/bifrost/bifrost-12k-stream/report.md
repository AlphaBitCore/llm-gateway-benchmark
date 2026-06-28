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
| bifrost | 1337.3 | 100.0 | 3072 | 163 |

## bifrost

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 27848 | 1392.4 | 100.0 | 33 | 67 | 108 | 147 | 28 |
| 2 | c100 | 28277 | 1413.8 | 100.0 | 61 | 162 | 254 | 316 | 55 |
| 3 | c200 | 69373 | 1387.5 | 100.0 | 79 | 555 | 727 | 1094 | 71 |
| 4 | c400 | 67536 | 1350.7 | 100.0 | 134 | 1085 | 1495 | 2154 | 117 |
| 5 | c800 | 66863 | 1337.3 | 100.0 | 185 | 2253 | 3072 | 4506 | 163 |

