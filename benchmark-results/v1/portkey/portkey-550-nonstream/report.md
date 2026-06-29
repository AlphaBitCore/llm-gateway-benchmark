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
| portkey | 8940.2 | 100.0 | 265 | 173 |

## portkey

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 141288 | 9419.2 | 100.0 | 4 | 14 | 20 | 65 | 4 |
| 2 | c100 | 145830 | 9722.0 | 100.0 | 9 | 20 | 26 | 56 | 9 |
| 3 | c200 | 143911 | 9594.1 | 100.0 | 17 | 34 | 68 | 101 | 17 |
| 4 | c400 | 140460 | 9364.0 | 100.0 | 39 | 64 | 109 | 130 | 39 |
| 5 | c800 | 419936 | 9331.9 | 100.0 | 82 | 125 | 161 | 181 | 82 |
| 6 | c1200 | 412116 | 9158.1 | 100.0 | 126 | 182 | 211 | 239 | 126 |
| 7 | c1600 | 402308 | 8940.2 | 100.0 | 173 | 235 | 265 | 298 | 173 |

