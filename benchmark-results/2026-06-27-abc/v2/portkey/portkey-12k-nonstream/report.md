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
| portkey | 4781.1 | 100.0 | 250 | 161 |

## portkey

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 75159 | 3757.9 | 100.0 | 9 | 39 | 56 | 86 | 9 |
| 2 | c100 | 99198 | 4959.9 | 100.0 | 18 | 34 | 63 | 101 | 18 |
| 3 | c200 | 248854 | 4977.1 | 100.0 | 39 | 66 | 100 | 133 | 39 |
| 4 | c400 | 249897 | 4997.9 | 100.0 | 77 | 117 | 150 | 182 | 77 |
| 5 | c800 | 239056 | 4781.1 | 100.0 | 161 | 221 | 250 | 284 | 161 |

