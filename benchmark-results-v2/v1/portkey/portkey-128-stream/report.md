# Benchmark report — `portkey-128-stream`

- profile: `stream-128`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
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
| portkey | 4314.0 | 100.0 | 419 | 376 |

## portkey

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 25763 | 1717.5 | 100.0 | 29 | 31 | 35 | 58 | 29 |
| 2 | c100 | 49090 | 3272.7 | 100.0 | 30 | 35 | 41 | 53 | 30 |
| 3 | c200 | 61344 | 4089.6 | 100.0 | 48 | 62 | 73 | 120 | 48 |
| 4 | c400 | 63284 | 4218.9 | 100.0 | 94 | 110 | 121 | 163 | 94 |
| 5 | c800 | 193640 | 4303.1 | 100.0 | 187 | 206 | 220 | 259 | 187 |
| 6 | c1200 | 193567 | 4301.5 | 100.0 | 282 | 304 | 316 | 355 | 282 |
| 7 | c1600 | 194129 | 4314.0 | 100.0 | 376 | 402 | 419 | 452 | 376 |

