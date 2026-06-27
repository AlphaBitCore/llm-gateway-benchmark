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
| portkey | 9043.5 | 100.0 | 267 | 170 |

## portkey

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 140206 | 9347.1 | 100.0 | 4 | 14 | 22 | 68 | 4 |
| 2 | c100 | 144339 | 9622.6 | 100.0 | 8 | 21 | 33 | 79 | 8 |
| 3 | c200 | 143582 | 9572.1 | 100.0 | 18 | 33 | 66 | 102 | 18 |
| 4 | c400 | 142603 | 9506.9 | 100.0 | 39 | 64 | 106 | 133 | 39 |
| 5 | c800 | 417884 | 9286.3 | 100.0 | 82 | 125 | 161 | 183 | 82 |
| 6 | c1200 | 418494 | 9299.9 | 100.0 | 124 | 179 | 207 | 235 | 124 |
| 7 | c1600 | 406957 | 9043.5 | 100.0 | 170 | 233 | 267 | 300 | 170 |

