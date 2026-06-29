# Benchmark report — `nexus-12k-stream-hooksoff-bodieson`

- profile: `stream`  ·  stages: `50:30s,100:30s,200:60s,400:60s,800:60s`  ·  nexus hooks: `off`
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
| nexus | 7896.3 | 100.0 | 292 | 89 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 177499 | 8875.0 | 100.0 | 5 | 11 | 17 | 31 | 4 |
| 2 | c100 | 164105 | 8205.2 | 100.0 | 9 | 32 | 50 | 80 | 8 |
| 3 | c200 | 330987 | 6619.7 | 100.0 | 22 | 84 | 121 | 183 | 21 |
| 4 | c400 | 380787 | 7615.7 | 100.0 | 42 | 134 | 189 | 271 | 41 |
| 5 | c800 | 394816 | 7896.3 | 100.0 | 90 | 207 | 292 | 507 | 89 |

