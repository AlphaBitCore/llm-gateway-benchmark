# Benchmark report — `tensorzero-128-nonstream`

- profile: `nonstream-128`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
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
| tensorzero | 23239.3 | 100.0 | 161 | 19 |

## tensorzero

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 20781 | 1385.4 | 100.0 | 50 | 59 | 60 | 60 | 1 |
| 2 | c100 | 36175 | 2411.7 | 100.0 | 50 | 60 | 60 | 61 | 1 |
| 3 | c200 | 66018 | 4401.2 | 100.0 | 50 | 60 | 60 | 61 | 2 |
| 4 | c400 | 123236 | 8215.7 | 100.0 | 50 | 60 | 61 | 68 | 3 |
| 5 | c800 | 702115 | 15602.6 | 100.0 | 51 | 62 | 70 | 79 | 5 |
| 6 | c1200 | 1017031 | 22600.7 | 100.0 | 55 | 70 | 80 | 90 | 7 |
| 7 | c1600 | 1045770 | 23239.3 | 100.0 | 69 | 111 | 161 | 220 | 19 |

