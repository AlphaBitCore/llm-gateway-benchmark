# Benchmark report — `bifrost-128-stream`

- profile: `stream-128`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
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
| bifrost | 3750.9 | 100.0 | 1724 | 195 |

## bifrost

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 55937 | 3729.1 | 100.0 | 9 | 39 | 57 | 80 | 7 |
| 2 | c100 | 56070 | 3738.0 | 100.0 | 19 | 77 | 116 | 163 | 16 |
| 3 | c200 | 56138 | 3742.5 | 100.0 | 34 | 163 | 221 | 318 | 30 |
| 4 | c400 | 55530 | 3702.0 | 100.0 | 78 | 306 | 429 | 616 | 70 |
| 5 | c800 | 166782 | 3706.3 | 100.0 | 120 | 662 | 920 | 1331 | 106 |
| 6 | c1200 | 165016 | 3667.0 | 100.0 | 198 | 973 | 1315 | 1839 | 175 |
| 7 | c1600 | 168791 | 3750.9 | 100.0 | 219 | 1315 | 1724 | 2335 | 195 |

