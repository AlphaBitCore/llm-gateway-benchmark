# Benchmark report — `nexus-550-stream-hooksoff-bodieson`

- profile: `stream-550`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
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
| nexus | 6986.2 | 100.0 | 940 | 150 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 100015 | 6667.7 | 100.0 | 6 | 16 | 24 | 38 | 4 |
| 2 | c100 | 107580 | 7172.0 | 100.0 | 11 | 35 | 58 | 101 | 8 |
| 3 | c200 | 92962 | 6197.5 | 100.0 | 20 | 103 | 193 | 288 | 17 |
| 4 | c400 | 108419 | 7227.9 | 100.0 | 35 | 179 | 290 | 425 | 32 |
| 5 | c800 | 323467 | 7188.2 | 100.0 | 67 | 370 | 535 | 735 | 64 |
| 6 | c1200 | 323372 | 7186.0 | 100.0 | 108 | 517 | 756 | 1077 | 104 |
| 7 | c1600 | 314381 | 6986.2 | 100.0 | 155 | 657 | 940 | 1339 | 150 |

