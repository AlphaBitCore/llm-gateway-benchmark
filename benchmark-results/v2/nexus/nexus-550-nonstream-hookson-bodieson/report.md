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
| nexus | 22964.2 | 100.0 | 201 | 62 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 441116 | 29407.7 | 100.0 | 1 | 4 | 8 | 16 | 1 |
| 2 | c100 | 423359 | 28223.9 | 100.0 | 3 | 10 | 18 | 29 | 3 |
| 3 | c200 | 285542 | 19036.1 | 100.0 | 6 | 34 | 60 | 107 | 6 |
| 4 | c400 | 294706 | 19647.1 | 100.0 | 14 | 59 | 93 | 144 | 14 |
| 5 | c800 | 888812 | 19751.4 | 100.0 | 34 | 95 | 138 | 214 | 34 |
| 6 | c1200 | 1041764 | 23150.3 | 100.0 | 46 | 105 | 150 | 238 | 46 |
| 7 | c1600 | 1033388 | 22964.2 | 100.0 | 62 | 134 | 201 | 372 | 62 |

