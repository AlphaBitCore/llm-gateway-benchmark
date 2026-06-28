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
| nexus | 35155.3 | 100.0 | 140 | 41 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 734522 | 48968.1 | 100.0 | 1 | 2 | 4 | 11 | 1 |
| 2 | c100 | 457903 | 30526.9 | 100.0 | 2 | 12 | 23 | 44 | 2 |
| 3 | c200 | 520112 | 34674.1 | 100.0 | 3 | 20 | 36 | 63 | 3 |
| 4 | c400 | 579685 | 38645.7 | 100.0 | 7 | 31 | 52 | 87 | 7 |
| 5 | c800 | 1727360 | 38385.8 | 100.0 | 17 | 51 | 79 | 136 | 17 |
| 6 | c1200 | 1854343 | 41207.6 | 100.0 | 25 | 62 | 99 | 174 | 25 |
| 7 | c1600 | 1581988 | 35155.3 | 100.0 | 41 | 80 | 140 | 1176 | 41 |

