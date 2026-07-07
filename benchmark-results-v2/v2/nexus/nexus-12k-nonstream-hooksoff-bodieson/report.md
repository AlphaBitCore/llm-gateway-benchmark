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
| nexus | 15299.6 | 100.0 | 246 | 31 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 289855 | 14492.8 | 100.0 | 3 | 8 | 11 | 16 | 3 |
| 2 | c100 | 325389 | 16269.5 | 100.0 | 4 | 17 | 26 | 38 | 4 |
| 3 | c200 | 894290 | 17885.8 | 100.0 | 4 | 39 | 61 | 91 | 4 |
| 4 | c400 | 946673 | 18933.5 | 100.0 | 6 | 80 | 136 | 206 | 6 |
| 5 | c800 | 764982 | 15299.6 | 100.0 | 31 | 139 | 246 | 3039 | 31 |

