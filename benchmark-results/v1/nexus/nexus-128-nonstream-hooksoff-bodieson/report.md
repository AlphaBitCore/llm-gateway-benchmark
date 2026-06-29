# Benchmark report — `nexus-128-nonstream-hooksoff-bodieson`

- profile: `nonstream-128`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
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
| nexus | 36229.4 | 100.0 | 146 | 41 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 676169 | 45077.9 | 100.0 | 1 | 2 | 5 | 12 | 1 |
| 2 | c100 | 424226 | 28281.7 | 100.0 | 2 | 13 | 25 | 44 | 2 |
| 3 | c200 | 520749 | 34716.6 | 100.0 | 3 | 19 | 36 | 62 | 3 |
| 4 | c400 | 546601 | 36440.1 | 100.0 | 7 | 34 | 56 | 92 | 7 |
| 5 | c800 | 1557485 | 34610.8 | 100.0 | 18 | 58 | 88 | 139 | 18 |
| 6 | c1200 | 1808447 | 40187.7 | 100.0 | 26 | 64 | 101 | 167 | 26 |
| 7 | c1600 | 1630324 | 36229.4 | 100.0 | 41 | 85 | 146 | 304 | 41 |

