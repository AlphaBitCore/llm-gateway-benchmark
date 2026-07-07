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
| nexus | 16519.2 | 100.0 | 306 | 14 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 291043 | 14552.1 | 100.0 | 3 | 8 | 11 | 18 | 3 |
| 2 | c100 | 326329 | 16316.5 | 100.0 | 4 | 17 | 25 | 39 | 4 |
| 3 | c200 | 899242 | 17984.8 | 100.0 | 4 | 39 | 60 | 89 | 4 |
| 4 | c400 | 947520 | 18950.4 | 100.0 | 6 | 79 | 134 | 199 | 6 |
| 5 | c800 | 825960 | 16519.2 | 100.0 | 14 | 167 | 306 | 1978 | 14 |

