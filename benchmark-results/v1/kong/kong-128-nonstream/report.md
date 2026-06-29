# Benchmark report — `kong-128-nonstream`

- profile: `nonstream-128`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
- gateways: `kong`
- mock upstream: shared (id `chatcmpl-mock`); all gateways forward to it over the private subnet
- **comparison metric: per-gateway TTFT** — the shared mock's upstream latency
  is common to every gateway, so it cancels in the gateway-to-gateway TTFT delta.

## Generator health (data validity gate)

If any row is INVALID the load generator (not the gateway) was the bottleneck —
those numbers don't count; raise `ulimit -n` on the loadtest box and re-run.

| gateway | verdict |
|---------|---------|
| kong | OK (fd_limit=1048576) |

## Headline (peak stage)

| gateway | rps | ok% | lat_p99 ms | ttft_p95 ms |
|---------|----:|----:|-----------:|------------:|
| kong | 19981.9 | 100.0 | 172 | 68 |

## kong

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 232959 | 15530.6 | 100.0 | 3 | 5 | 17 | 30 | 3 |
| 2 | c100 | 262959 | 17530.6 | 100.0 | 5 | 10 | 31 | 56 | 5 |
| 3 | c200 | 280735 | 18715.7 | 100.0 | 9 | 18 | 60 | 78 | 9 |
| 4 | c400 | 291476 | 19431.7 | 100.0 | 18 | 36 | 88 | 101 | 18 |
| 5 | c800 | 892089 | 19824.2 | 100.0 | 34 | 100 | 116 | 130 | 34 |
| 6 | c1200 | 893218 | 19849.3 | 100.0 | 52 | 129 | 143 | 155 | 52 |
| 7 | c1600 | 899187 | 19981.9 | 100.0 | 68 | 154 | 172 | 183 | 68 |

