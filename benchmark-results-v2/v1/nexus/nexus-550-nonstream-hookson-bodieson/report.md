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
| nexus | 25157.9 | 100.0 | 210 | 55 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 436693 | 29112.9 | 100.0 | 1 | 4 | 8 | 17 | 1 |
| 2 | c100 | 398852 | 26590.1 | 100.0 | 3 | 11 | 20 | 33 | 3 |
| 3 | c200 | 351633 | 23442.2 | 100.0 | 5 | 27 | 45 | 79 | 5 |
| 4 | c400 | 398841 | 26589.4 | 100.0 | 10 | 43 | 81 | 140 | 10 |
| 5 | c800 | 1136665 | 25259.2 | 100.0 | 26 | 76 | 114 | 180 | 26 |
| 6 | c1200 | 1125113 | 25002.5 | 100.0 | 41 | 107 | 160 | 259 | 41 |
| 7 | c1600 | 1132107 | 25157.9 | 100.0 | 55 | 136 | 210 | 318 | 55 |

