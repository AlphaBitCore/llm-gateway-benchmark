# Benchmark report — `nexus-12k-nonstream-hookson-bodieson`

- profile: `nonstream`  ·  stages: `50:30s,100:30s,200:60s,400:60s,800:60s`  ·  nexus hooks: `on`
- gateways: `nexus`
- mock upstream: shared (id `chatcmpl-mock`); all gateways forward to it over the private subnet
- **comparison metric: per-gateway TTFT** — the shared mock's upstream latency
  is common to every gateway, so it cancels in the gateway-to-gateway TTFT delta.

## Generator health (data validity gate)

If any row is INVALID the load generator (not the gateway) was the bottleneck —
those numbers don't count; raise `ulimit -n` on the loadtest box and re-run.

| gateway | verdict |
|---------|---------|
| nexus | OK (fd_limit=1048576) |

## Headline (peak stage)

| gateway | rps | ok% | lat_p99 ms | ttft_p95 ms |
|---------|----:|----:|-----------:|------------:|
| nexus | 5909.1 | 100.0 | 290 | 132 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 175656 | 8782.8 | 100.0 | 5 | 12 | 17 | 27 | 5 |
| 2 | c100 | 165486 | 8274.3 | 100.0 | 10 | 26 | 41 | 66 | 10 |
| 3 | c200 | 265173 | 5303.5 | 100.0 | 32 | 88 | 122 | 174 | 32 |
| 4 | c400 | 289455 | 5789.1 | 100.0 | 63 | 130 | 173 | 238 | 63 |
| 5 | c800 | 295456 | 5909.1 | 100.0 | 132 | 228 | 290 | 372 | 132 |

