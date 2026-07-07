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
| kong | 5653.1 | 100.0 | 1053 | 179 |

## kong

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 57227 | 3815.1 | 100.0 | 5 | 68 | 114 | 150 | 4 |
| 2 | c100 | 67163 | 4477.5 | 100.0 | 8 | 101 | 142 | 173 | 6 |
| 3 | c200 | 74212 | 4947.5 | 100.0 | 20 | 140 | 184 | 235 | 18 |
| 4 | c400 | 80009 | 5333.9 | 100.0 | 57 | 205 | 263 | 306 | 54 |
| 5 | c800 | 248155 | 5514.6 | 100.0 | 112 | 411 | 543 | 690 | 109 |
| 6 | c1200 | 250921 | 5576.0 | 100.0 | 140 | 682 | 981 | 1167 | 137 |
| 7 | c1600 | 254389 | 5653.1 | 100.0 | 182 | 842 | 1053 | 1315 | 179 |

