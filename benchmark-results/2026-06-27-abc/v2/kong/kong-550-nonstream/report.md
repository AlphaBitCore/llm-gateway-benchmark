# Benchmark report — `kong-550-nonstream`

- profile: `nonstream-550`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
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
| kong | 25799.2 | 100.0 | 137 | 54 |

## kong

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 315403 | 21026.9 | 100.0 | 2 | 4 | 16 | 30 | 2 |
| 2 | c100 | 377463 | 25164.2 | 100.0 | 4 | 7 | 26 | 43 | 3 |
| 3 | c200 | 401414 | 26760.9 | 100.0 | 6 | 14 | 46 | 64 | 6 |
| 4 | c400 | 396610 | 26440.7 | 100.0 | 13 | 27 | 71 | 80 | 13 |
| 5 | c800 | 1175537 | 26123.0 | 100.0 | 26 | 78 | 96 | 109 | 25 |
| 6 | c1200 | 1167191 | 25937.6 | 100.0 | 39 | 102 | 119 | 129 | 39 |
| 7 | c1600 | 1160964 | 25799.2 | 100.0 | 54 | 123 | 137 | 144 | 54 |

