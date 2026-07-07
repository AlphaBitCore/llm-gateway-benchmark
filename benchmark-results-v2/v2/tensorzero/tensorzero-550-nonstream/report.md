# Benchmark report — `tensorzero-550-nonstream`

- profile: `nonstream-550`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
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
| tensorzero | 17126.7 | 100.0 | 186 | 78 |

## tensorzero

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 90130 | 6008.7 | 100.0 | 1 | 50 | 58 | 60 | 1 |
| 2 | c100 | 228790 | 15252.7 | 100.0 | 1 | 49 | 58 | 62 | 1 |
| 3 | c200 | 310844 | 20722.9 | 100.0 | 5 | 51 | 61 | 66 | 4 |
| 4 | c400 | 298345 | 19889.7 | 100.0 | 13 | 60 | 70 | 110 | 11 |
| 5 | c800 | 783216 | 17404.8 | 100.0 | 40 | 93 | 129 | 271 | 30 |
| 6 | c1200 | 945628 | 21014.0 | 83.1 | 50 | 95 | 119 | 273 | 49 |
| 7 | c1600 | 770701 | 17126.7 | 100.0 | 89 | 152 | 186 | 242 | 78 |

