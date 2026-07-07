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
| kong | 20257.6 | 100.0 | 176 | 67 |

## kong

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 222500 | 14833.3 | 100.0 | 3 | 6 | 18 | 36 | 3 |
| 2 | c100 | 243006 | 16200.4 | 100.0 | 5 | 11 | 34 | 62 | 5 |
| 3 | c200 | 271077 | 18071.8 | 100.0 | 10 | 19 | 64 | 84 | 10 |
| 4 | c400 | 285869 | 19057.9 | 100.0 | 18 | 37 | 91 | 103 | 18 |
| 5 | c800 | 903785 | 20084.1 | 100.0 | 33 | 100 | 124 | 144 | 33 |
| 6 | c1200 | 901643 | 20036.5 | 100.0 | 51 | 133 | 150 | 167 | 51 |
| 7 | c1600 | 911593 | 20257.6 | 100.0 | 67 | 156 | 176 | 195 | 67 |

