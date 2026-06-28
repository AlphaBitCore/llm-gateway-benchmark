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
| nexus | 5936.8 | 100.0 | 306 | 130 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 175710 | 8785.5 | 100.0 | 5 | 12 | 17 | 27 | 5 |
| 2 | c100 | 176579 | 8829.0 | 100.0 | 10 | 24 | 36 | 53 | 10 |
| 3 | c200 | 261264 | 5225.3 | 100.0 | 32 | 90 | 127 | 188 | 32 |
| 4 | c400 | 283209 | 5664.2 | 100.0 | 64 | 134 | 183 | 237 | 64 |
| 5 | c800 | 296842 | 5936.8 | 100.0 | 130 | 231 | 306 | 392 | 130 |

