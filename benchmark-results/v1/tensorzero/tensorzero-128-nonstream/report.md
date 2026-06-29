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
| tensorzero | 23026.0 | 100.0 | 164 | 20 |

## tensorzero

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 20902 | 1393.5 | 100.0 | 50 | 59 | 60 | 60 | 1 |
| 2 | c100 | 37148 | 2476.5 | 100.0 | 50 | 60 | 60 | 60 | 1 |
| 3 | c200 | 65982 | 4398.8 | 100.0 | 50 | 60 | 60 | 61 | 2 |
| 4 | c400 | 121766 | 8117.7 | 100.0 | 50 | 60 | 61 | 69 | 3 |
| 5 | c800 | 698359 | 15519.1 | 100.0 | 51 | 63 | 70 | 78 | 5 |
| 6 | c1200 | 1012666 | 22503.7 | 100.0 | 56 | 70 | 79 | 88 | 7 |
| 7 | c1600 | 1036169 | 23026.0 | 100.0 | 69 | 110 | 164 | 240 | 20 |

