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
| nexus | 24594.9 | 100.0 | 206 | 57 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 481032 | 32068.8 | 100.0 | 1 | 3 | 8 | 17 | 1 |
| 2 | c100 | 457912 | 30527.5 | 100.0 | 2 | 9 | 17 | 30 | 2 |
| 3 | c200 | 316637 | 21109.1 | 100.0 | 5 | 31 | 57 | 102 | 5 |
| 4 | c400 | 332941 | 22196.1 | 100.0 | 12 | 52 | 87 | 155 | 12 |
| 5 | c800 | 978493 | 21744.3 | 100.0 | 30 | 88 | 131 | 216 | 30 |
| 6 | c1200 | 1175045 | 26112.1 | 100.0 | 40 | 95 | 147 | 269 | 40 |
| 7 | c1600 | 1106770 | 24594.9 | 100.0 | 57 | 119 | 206 | 1798 | 57 |

