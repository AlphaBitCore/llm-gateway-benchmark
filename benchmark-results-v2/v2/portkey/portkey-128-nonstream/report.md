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
| portkey | 9671.4 | 100.0 | 255 | 161 |

## portkey

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 145778 | 9718.5 | 100.0 | 4 | 14 | 20 | 68 | 4 |
| 2 | c100 | 151128 | 10075.2 | 100.0 | 8 | 21 | 35 | 81 | 8 |
| 3 | c200 | 151370 | 10091.3 | 100.0 | 17 | 34 | 64 | 99 | 17 |
| 4 | c400 | 143617 | 9574.5 | 100.0 | 38 | 64 | 110 | 132 | 37 |
| 5 | c800 | 434643 | 9658.7 | 100.0 | 80 | 119 | 160 | 183 | 80 |
| 6 | c1200 | 439539 | 9767.5 | 100.0 | 117 | 172 | 203 | 228 | 117 |
| 7 | c1600 | 435215 | 9671.4 | 100.0 | 161 | 221 | 255 | 288 | 161 |

