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
| portkey | 4781.5 | 100.0 | 244 | 161 |

## portkey

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 76289 | 3814.4 | 100.0 | 11 | 36 | 54 | 86 | 11 |
| 2 | c100 | 98504 | 4925.2 | 100.0 | 18 | 33 | 66 | 101 | 18 |
| 3 | c200 | 251043 | 5020.9 | 100.0 | 36 | 59 | 92 | 121 | 36 |
| 4 | c400 | 250298 | 5006.0 | 100.0 | 76 | 114 | 147 | 169 | 76 |
| 5 | c800 | 239075 | 4781.5 | 100.0 | 161 | 217 | 244 | 282 | 161 |

