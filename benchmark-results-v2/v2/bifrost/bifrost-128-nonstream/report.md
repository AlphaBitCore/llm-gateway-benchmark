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
| bifrost | 27335.2 | 100.0 | 130 | 53 |

## bifrost

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 433734 | 28915.6 | 100.0 | 1 | 4 | 7 | 13 | 1 |
| 2 | c100 | 440062 | 29337.5 | 100.0 | 3 | 8 | 15 | 26 | 3 |
| 3 | c200 | 437058 | 29137.2 | 100.0 | 5 | 19 | 30 | 48 | 5 |
| 4 | c400 | 419792 | 27986.1 | 100.0 | 11 | 38 | 55 | 76 | 11 |
| 5 | c800 | 1256718 | 27927.1 | 100.0 | 26 | 61 | 83 | 120 | 26 |
| 6 | c1200 | 1204778 | 26772.8 | 100.0 | 41 | 87 | 118 | 192 | 41 |
| 7 | c1600 | 1230082 | 27335.2 | 100.0 | 53 | 104 | 130 | 179 | 53 |

