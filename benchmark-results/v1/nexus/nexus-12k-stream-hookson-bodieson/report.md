# Benchmark report — `nexus-12k-stream-hookson-bodieson`

- profile: `stream`  ·  stages: `50:30s,100:30s,200:60s,400:60s,800:60s`  ·  nexus hooks: `on`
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
| nexus | 4876.0 | 100.0 | 341 | 156 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 97597 | 4879.9 | 100.0 | 9 | 21 | 29 | 41 | 9 |
| 2 | c100 | 97279 | 4863.9 | 100.0 | 16 | 54 | 99 | 138 | 15 |
| 3 | c200 | 248904 | 4978.1 | 100.0 | 26 | 135 | 219 | 325 | 25 |
| 4 | c400 | 241502 | 4830.0 | 100.0 | 63 | 255 | 415 | 608 | 62 |
| 5 | c800 | 243799 | 4876.0 | 100.0 | 157 | 244 | 341 | 563 | 156 |

