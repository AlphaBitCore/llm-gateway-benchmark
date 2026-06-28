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
| nexus | 23874.0 | 100.0 | 199 | 59 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 488052 | 32536.8 | 100.0 | 1 | 3 | 7 | 15 | 1 |
| 2 | c100 | 470690 | 31379.3 | 100.0 | 2 | 9 | 16 | 29 | 2 |
| 3 | c200 | 325586 | 21705.7 | 100.0 | 5 | 30 | 55 | 98 | 5 |
| 4 | c400 | 341292 | 22752.8 | 100.0 | 13 | 50 | 79 | 121 | 12 |
| 5 | c800 | 1101186 | 24470.8 | 100.0 | 27 | 77 | 112 | 195 | 27 |
| 6 | c1200 | 1156130 | 25691.8 | 100.0 | 41 | 98 | 146 | 254 | 41 |
| 7 | c1600 | 1074332 | 23874.0 | 100.0 | 60 | 125 | 199 | 1561 | 59 |

