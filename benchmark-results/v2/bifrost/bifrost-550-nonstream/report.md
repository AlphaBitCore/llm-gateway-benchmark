# Benchmark report — `bifrost-550-nonstream`

- profile: `nonstream-550`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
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
| bifrost | 23080.0 | 100.0 | 167 | 63 |

## bifrost

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 387795 | 25853.0 | 100.0 | 2 | 4 | 6 | 13 | 2 |
| 2 | c100 | 396619 | 26441.3 | 100.0 | 3 | 9 | 16 | 26 | 3 |
| 3 | c200 | 395836 | 26389.1 | 100.0 | 6 | 20 | 32 | 50 | 6 |
| 4 | c400 | 378298 | 25219.9 | 100.0 | 12 | 42 | 63 | 93 | 12 |
| 5 | c800 | 1101981 | 24488.5 | 100.0 | 29 | 70 | 99 | 147 | 29 |
| 6 | c1200 | 1048644 | 23303.2 | 100.0 | 47 | 99 | 142 | 212 | 47 |
| 7 | c1600 | 1038601 | 23080.0 | 100.0 | 63 | 124 | 167 | 238 | 63 |

