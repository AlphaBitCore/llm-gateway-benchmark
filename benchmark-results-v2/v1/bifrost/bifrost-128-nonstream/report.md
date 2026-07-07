# Benchmark report — `bifrost-128-nonstream`

- profile: `nonstream-128`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
- gateways: `bifrost`
- mock upstream: shared (id `chatcmpl-mock`); all gateways forward to it over the private subnet
- **comparison metric: per-gateway TTFT** — the shared mock's upstream latency
  is common to every gateway, so it cancels in the gateway-to-gateway TTFT delta.

## Generator health (data validity gate)

If any row is INVALID the load generator (not the gateway) was the bottleneck —
those numbers don't count; raise `ulimit -n` on the loadtest box and re-run.

| gateway | verdict |
|---------|---------|
| bifrost | OK (fd_limit=1048576) |

## Headline (peak stage)

| gateway | rps | ok% | lat_p99 ms | ttft_p95 ms |
|---------|----:|----:|-----------:|------------:|
| bifrost | 27171.6 | 100.0 | 133 | 54 |

## bifrost

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 420667 | 28044.5 | 100.0 | 1 | 4 | 7 | 15 | 1 |
| 2 | c100 | 431792 | 28786.1 | 100.0 | 3 | 9 | 15 | 27 | 3 |
| 3 | c200 | 419276 | 27951.7 | 100.0 | 5 | 20 | 32 | 51 | 5 |
| 4 | c400 | 416313 | 27754.2 | 100.0 | 11 | 38 | 55 | 76 | 11 |
| 5 | c800 | 1224896 | 27219.9 | 100.0 | 26 | 63 | 85 | 122 | 26 |
| 6 | c1200 | 1217752 | 27061.2 | 100.0 | 41 | 85 | 112 | 156 | 41 |
| 7 | c1600 | 1222723 | 27171.6 | 100.0 | 54 | 105 | 133 | 187 | 54 |

