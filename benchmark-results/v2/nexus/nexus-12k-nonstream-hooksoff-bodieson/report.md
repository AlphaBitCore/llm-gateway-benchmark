# Benchmark report — `nexus-12k-nonstream-hooksoff-bodieson`

- profile: `nonstream`  ·  stages: `50:30s,100:30s,200:60s,400:60s,800:60s`  ·  nexus hooks: `off`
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
| nexus | 12018.0 | 100.0 | 275 | 58 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 284613 | 14230.6 | 100.0 | 3 | 8 | 11 | 18 | 3 |
| 2 | c100 | 239750 | 11987.5 | 100.0 | 5 | 25 | 41 | 68 | 5 |
| 3 | c200 | 707176 | 14143.5 | 100.0 | 6 | 49 | 77 | 120 | 6 |
| 4 | c400 | 665450 | 13309.0 | 100.0 | 17 | 88 | 161 | 372 | 17 |
| 5 | c800 | 600898 | 12018.0 | 100.0 | 59 | 161 | 275 | 567 | 58 |

