# Benchmark report — `portkey-12k-nonstream`

- profile: `nonstream`  ·  stages: `50:30s,100:30s,200:60s,400:60s,800:60s`  ·  nexus hooks: `off`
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
| portkey | 4687.1 | 100.0 | 251 | 164 |

## portkey

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 73962 | 3698.1 | 100.0 | 9 | 40 | 57 | 86 | 9 |
| 2 | c100 | 99467 | 4973.4 | 100.0 | 18 | 34 | 64 | 99 | 18 |
| 3 | c200 | 252148 | 5043.0 | 100.0 | 37 | 60 | 92 | 121 | 37 |
| 4 | c400 | 252446 | 5048.9 | 100.0 | 76 | 114 | 145 | 165 | 76 |
| 5 | c800 | 234355 | 4687.1 | 100.0 | 164 | 223 | 251 | 286 | 164 |

