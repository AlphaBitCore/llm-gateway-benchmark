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
| kong | 20882.2 | 100.0 | 176 | 67 |

## kong

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 210838 | 14055.9 | 100.0 | 3 | 6 | 20 | 39 | 3 |
| 2 | c100 | 259924 | 17328.3 | 100.0 | 5 | 11 | 33 | 60 | 5 |
| 3 | c200 | 291719 | 19447.9 | 100.0 | 9 | 17 | 56 | 76 | 9 |
| 4 | c400 | 303785 | 20252.3 | 100.0 | 17 | 35 | 83 | 102 | 17 |
| 5 | c800 | 938239 | 20849.8 | 100.0 | 32 | 93 | 111 | 122 | 32 |
| 6 | c1200 | 936712 | 20815.8 | 100.0 | 50 | 122 | 141 | 148 | 50 |
| 7 | c1600 | 939701 | 20882.2 | 100.0 | 67 | 150 | 176 | 187 | 67 |

