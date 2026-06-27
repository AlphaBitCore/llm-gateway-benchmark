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
| bifrost | 22806.1 | 100.0 | 178 | 64 |

## bifrost

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 383569 | 25571.3 | 100.0 | 2 | 4 | 7 | 14 | 2 |
| 2 | c100 | 382719 | 25514.6 | 100.0 | 3 | 10 | 17 | 27 | 3 |
| 3 | c200 | 383083 | 25538.9 | 100.0 | 6 | 21 | 34 | 52 | 6 |
| 4 | c400 | 375289 | 25019.3 | 100.0 | 12 | 42 | 60 | 85 | 12 |
| 5 | c800 | 1076423 | 23920.5 | 100.0 | 30 | 72 | 104 | 159 | 30 |
| 6 | c1200 | 1033706 | 22971.2 | 100.0 | 48 | 100 | 140 | 204 | 48 |
| 7 | c1600 | 1026273 | 22806.1 | 100.0 | 64 | 126 | 178 | 246 | 64 |

