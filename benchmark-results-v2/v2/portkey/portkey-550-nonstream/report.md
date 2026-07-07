# Benchmark report — `portkey-550-nonstream`

- profile: `nonstream-550`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
- gateways: `portkey`
- mock upstream: shared (id `chatcmpl-mock`); all gateways forward to it over the private subnet
- **comparison metric: per-gateway TTFT** — the shared mock's upstream latency
  is common to every gateway, so it cancels in the gateway-to-gateway TTFT delta.

## Generator health (data validity gate)

If any row is INVALID the load generator (not the gateway) was the bottleneck —
those numbers don't count; raise `ulimit -n` on the loadtest box and re-run.

| gateway | verdict |
|---------|---------|
| portkey | OK (fd_limit=1048576) |

## Headline (peak stage)

| gateway | rps | ok% | lat_p99 ms | ttft_p95 ms |
|---------|----:|----:|-----------:|------------:|
| portkey | 9052.2 | 100.0 | 269 | 168 |

## portkey

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 139829 | 9321.9 | 100.0 | 4 | 14 | 22 | 68 | 4 |
| 2 | c100 | 144660 | 9644.0 | 100.0 | 8 | 22 | 34 | 79 | 8 |
| 3 | c200 | 144892 | 9659.5 | 100.0 | 18 | 33 | 66 | 97 | 18 |
| 4 | c400 | 139668 | 9311.2 | 100.0 | 40 | 65 | 113 | 132 | 40 |
| 5 | c800 | 413783 | 9195.2 | 100.0 | 83 | 127 | 162 | 188 | 83 |
| 6 | c1200 | 418834 | 9307.4 | 100.0 | 120 | 187 | 221 | 261 | 120 |
| 7 | c1600 | 407350 | 9052.2 | 100.0 | 168 | 234 | 269 | 306 | 168 |

