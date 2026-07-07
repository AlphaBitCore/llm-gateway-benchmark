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
| nexus | 22589.4 | 100.0 | 261 | 60 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 438427 | 29228.5 | 100.0 | 1 | 4 | 8 | 17 | 1 |
| 2 | c100 | 418316 | 27887.7 | 100.0 | 3 | 10 | 18 | 31 | 3 |
| 3 | c200 | 395362 | 26357.5 | 100.0 | 5 | 23 | 39 | 71 | 5 |
| 4 | c400 | 398420 | 26561.3 | 100.0 | 11 | 42 | 77 | 140 | 11 |
| 5 | c800 | 1168445 | 25965.4 | 100.0 | 26 | 74 | 111 | 168 | 25 |
| 6 | c1200 | 1147848 | 25507.7 | 100.0 | 41 | 104 | 160 | 267 | 41 |
| 7 | c1600 | 1016521 | 22589.4 | 100.0 | 60 | 156 | 261 | 452 | 60 |

