# Benchmark report — `kong-128-stream`

- profile: `stream-128`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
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
| kong | 9703.8 | 100.0 | 662 | 105 |

## kong

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 98326 | 6555.1 | 100.0 | 3 | 32 | 86 | 126 | 3 |
| 2 | c100 | 113870 | 7591.3 | 100.0 | 5 | 64 | 118 | 149 | 4 |
| 3 | c200 | 126933 | 8462.2 | 100.0 | 9 | 100 | 148 | 185 | 8 |
| 4 | c400 | 136892 | 9126.1 | 100.0 | 26 | 142 | 193 | 273 | 25 |
| 5 | c800 | 430208 | 9560.2 | 100.0 | 63 | 240 | 323 | 409 | 62 |
| 6 | c1200 | 435547 | 9678.8 | 100.0 | 88 | 388 | 555 | 702 | 87 |
| 7 | c1600 | 436673 | 9703.8 | 100.0 | 106 | 519 | 662 | 772 | 105 |

