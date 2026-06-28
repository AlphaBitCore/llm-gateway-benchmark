# Benchmark report — `kong-550-stream`

- profile: `stream-550`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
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
| kong | 6327.2 | 100.0 | 936 | 177 |

## kong

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 66320 | 4421.3 | 100.0 | 5 | 55 | 106 | 135 | 3 |
| 2 | c100 | 75926 | 5061.7 | 100.0 | 7 | 92 | 139 | 176 | 5 |
| 3 | c200 | 84867 | 5657.8 | 100.0 | 15 | 133 | 178 | 227 | 14 |
| 4 | c400 | 89963 | 5997.5 | 100.0 | 49 | 184 | 251 | 304 | 46 |
| 5 | c800 | 278090 | 6179.8 | 100.0 | 104 | 357 | 535 | 678 | 102 |
| 6 | c1200 | 281763 | 6261.4 | 100.0 | 138 | 571 | 788 | 920 | 136 |
| 7 | c1600 | 284724 | 6327.2 | 100.0 | 179 | 727 | 936 | 1077 | 177 |

