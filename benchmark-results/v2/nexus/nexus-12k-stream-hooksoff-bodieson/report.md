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
| nexus | 8591.4 | 100.0 | 263 | 83 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 181012 | 9050.6 | 100.0 | 5 | 11 | 17 | 35 | 4 |
| 2 | c100 | 164169 | 8208.5 | 100.0 | 9 | 32 | 53 | 91 | 8 |
| 3 | c200 | 322331 | 6446.6 | 100.0 | 23 | 85 | 124 | 180 | 22 |
| 4 | c400 | 381241 | 7624.8 | 100.0 | 42 | 133 | 189 | 267 | 41 |
| 5 | c800 | 429570 | 8591.4 | 100.0 | 84 | 190 | 263 | 411 | 83 |

