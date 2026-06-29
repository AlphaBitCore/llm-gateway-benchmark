# Benchmark report — `portkey-128-nonstream`

- profile: `nonstream-128`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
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
| portkey | 9584.7 | 100.0 | 269 | 158 |

## portkey

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 146167 | 9744.5 | 100.0 | 4 | 14 | 23 | 68 | 4 |
| 2 | c100 | 150374 | 10024.9 | 100.0 | 8 | 21 | 34 | 80 | 8 |
| 3 | c200 | 151377 | 10091.8 | 100.0 | 17 | 34 | 61 | 100 | 17 |
| 4 | c400 | 149869 | 9991.3 | 100.0 | 37 | 61 | 104 | 128 | 37 |
| 5 | c800 | 442674 | 9837.2 | 100.0 | 79 | 116 | 157 | 180 | 79 |
| 6 | c1200 | 443323 | 9851.6 | 100.0 | 107 | 189 | 228 | 275 | 107 |
| 7 | c1600 | 431311 | 9584.7 | 100.0 | 158 | 232 | 269 | 314 | 158 |

