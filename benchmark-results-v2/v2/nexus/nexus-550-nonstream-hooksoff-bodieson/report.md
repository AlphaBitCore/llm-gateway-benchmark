# Benchmark report — `nexus-550-nonstream-hooksoff-bodieson`

- profile: `nonstream-550`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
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
| nexus | 39753.8 | 100.0 | 130 | 35 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 641667 | 42777.8 | 100.0 | 1 | 2 | 5 | 13 | 1 |
| 2 | c100 | 677280 | 45152.0 | 100.0 | 2 | 6 | 12 | 23 | 2 |
| 3 | c200 | 662156 | 44143.7 | 100.0 | 3 | 13 | 25 | 50 | 3 |
| 4 | c400 | 673475 | 44898.3 | 100.0 | 6 | 25 | 40 | 66 | 6 |
| 5 | c800 | 1814934 | 40331.9 | 100.0 | 16 | 47 | 72 | 116 | 16 |
| 6 | c1200 | 1590282 | 35339.6 | 100.0 | 29 | 78 | 116 | 195 | 29 |
| 7 | c1600 | 1788922 | 39753.8 | 100.0 | 35 | 85 | 130 | 207 | 35 |

