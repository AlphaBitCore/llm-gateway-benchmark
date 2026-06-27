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
| portkey | 4801.3 | 100.0 | 246 | 161 |

## portkey

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 72490 | 3624.5 | 100.0 | 10 | 42 | 56 | 85 | 10 |
| 2 | c100 | 96978 | 4848.9 | 100.0 | 18 | 37 | 65 | 101 | 18 |
| 3 | c200 | 248280 | 4965.6 | 100.0 | 38 | 62 | 95 | 124 | 38 |
| 4 | c400 | 249082 | 4981.6 | 100.0 | 77 | 117 | 149 | 176 | 77 |
| 5 | c800 | 240066 | 4801.3 | 100.0 | 161 | 217 | 246 | 280 | 161 |

