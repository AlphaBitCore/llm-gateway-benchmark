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
| bifrost | 22336.9 | 100.0 | 173 | 65 |

## bifrost

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 381095 | 25406.3 | 100.0 | 2 | 4 | 7 | 14 | 2 |
| 2 | c100 | 379980 | 25332.0 | 100.0 | 3 | 10 | 17 | 27 | 3 |
| 3 | c200 | 370990 | 24732.7 | 100.0 | 6 | 22 | 36 | 54 | 6 |
| 4 | c400 | 365215 | 24347.7 | 100.0 | 13 | 43 | 64 | 95 | 13 |
| 5 | c800 | 1012073 | 22490.5 | 100.0 | 32 | 77 | 105 | 150 | 32 |
| 6 | c1200 | 1027956 | 22843.5 | 100.0 | 48 | 100 | 143 | 205 | 48 |
| 7 | c1600 | 1005159 | 22336.9 | 100.0 | 65 | 129 | 173 | 248 | 65 |

