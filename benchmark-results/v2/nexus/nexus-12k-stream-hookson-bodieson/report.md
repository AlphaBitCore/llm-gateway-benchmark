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
| nexus | 4934.8 | 100.0 | 503 | 151 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 97002 | 4850.1 | 100.0 | 9 | 21 | 28 | 41 | 9 |
| 2 | c100 | 99666 | 4983.3 | 100.0 | 15 | 52 | 93 | 135 | 15 |
| 3 | c200 | 245593 | 4911.9 | 100.0 | 26 | 141 | 220 | 318 | 26 |
| 4 | c400 | 247465 | 4949.3 | 100.0 | 60 | 258 | 394 | 563 | 58 |
| 5 | c800 | 246739 | 4934.8 | 100.0 | 152 | 280 | 503 | 772 | 151 |

