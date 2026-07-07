# Benchmark report — `nexus-128-nonstream-hookson-bodieson`

- profile: `nonstream-128`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `on`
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
| nexus | 24624.2 | 100.0 | 211 | 56 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 475863 | 31724.2 | 100.0 | 1 | 4 | 8 | 17 | 1 |
| 2 | c100 | 452252 | 30150.1 | 100.0 | 2 | 10 | 18 | 30 | 2 |
| 3 | c200 | 434063 | 28937.5 | 100.0 | 5 | 21 | 34 | 60 | 5 |
| 4 | c400 | 428904 | 28593.6 | 100.0 | 9 | 41 | 77 | 143 | 9 |
| 5 | c800 | 1137136 | 25269.7 | 100.0 | 26 | 79 | 121 | 192 | 26 |
| 6 | c1200 | 1232323 | 27385.0 | 100.0 | 38 | 99 | 148 | 235 | 37 |
| 7 | c1600 | 1108090 | 24624.2 | 100.0 | 56 | 143 | 211 | 355 | 56 |

