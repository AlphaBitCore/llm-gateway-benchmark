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
| nexus | 12191.7 | 100.0 | 259 | 59 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 283428 | 14171.4 | 100.0 | 3 | 8 | 11 | 17 | 3 |
| 2 | c100 | 246539 | 12327.0 | 100.0 | 5 | 23 | 41 | 71 | 5 |
| 3 | c200 | 691386 | 13827.7 | 100.0 | 8 | 47 | 76 | 130 | 8 |
| 4 | c400 | 672167 | 13443.3 | 100.0 | 20 | 84 | 139 | 302 | 20 |
| 5 | c800 | 609587 | 12191.7 | 100.0 | 59 | 155 | 259 | 629 | 59 |

