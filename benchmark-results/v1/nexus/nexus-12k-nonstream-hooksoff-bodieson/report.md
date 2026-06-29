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
| nexus | 12147.5 | 100.0 | 269 | 56 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 281997 | 14099.9 | 100.0 | 3 | 8 | 11 | 17 | 3 |
| 2 | c100 | 238660 | 11933.0 | 100.0 | 5 | 25 | 42 | 69 | 5 |
| 3 | c200 | 680659 | 13613.2 | 100.0 | 7 | 49 | 78 | 141 | 7 |
| 4 | c400 | 659289 | 13185.8 | 100.0 | 17 | 88 | 173 | 472 | 17 |
| 5 | c800 | 607374 | 12147.5 | 100.0 | 56 | 162 | 269 | 764 | 56 |

