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
| portkey | 4810.6 | 100.0 | 246 | 161 |

## portkey

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 75485 | 3774.2 | 100.0 | 9 | 40 | 56 | 87 | 9 |
| 2 | c100 | 97649 | 4882.4 | 100.0 | 18 | 35 | 65 | 100 | 18 |
| 3 | c200 | 252939 | 5058.8 | 100.0 | 37 | 59 | 91 | 119 | 37 |
| 4 | c400 | 252846 | 5056.9 | 100.0 | 74 | 119 | 152 | 185 | 74 |
| 5 | c800 | 240531 | 4810.6 | 100.0 | 161 | 218 | 246 | 282 | 161 |

