# Benchmark report — `tensorzero-12k-stream`

- profile: `stream`  ·  stages: `50:30s,100:30s,200:60s,400:60s,800:60s`  ·  nexus hooks: `off`
- gateways: `tensorzero`
- mock upstream: shared (id `chatcmpl-mock`); all gateways forward to it over the private subnet
- **comparison metric: per-gateway TTFT** — the shared mock's upstream latency
  is common to every gateway, so it cancels in the gateway-to-gateway TTFT delta.

## Generator health (data validity gate)

If any row is INVALID the load generator (not the gateway) was the bottleneck —
those numbers don't count; raise `ulimit -n` on the loadtest box and re-run.

| gateway | verdict |
|---------|---------|
| tensorzero | OK (fd_limit=1048576) |

## Headline (peak stage)

| gateway | rps | ok% | lat_p99 ms | ttft_p95 ms |
|---------|----:|----:|-----------:|------------:|
| tensorzero | 1525.8 | 100.0 | 2011 | 6 |

## tensorzero

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 18125 | 906.2 | 100.0 | 50 | 70 | 90 | 140 | 3 |
| 2 | c100 | 33105 | 1655.2 | 100.0 | 60 | 80 | 90 | 100 | 4 |
| 3 | c200 | 93146 | 1862.9 | 100.0 | 100 | 180 | 221 | 300 | 7 |
| 4 | c400 | 85441 | 1708.8 | 100.0 | 200 | 484 | 711 | 1110 | 6 |
| 5 | c800 | 76291 | 1525.8 | 100.0 | 392 | 1372 | 2011 | 2531 | 6 |

