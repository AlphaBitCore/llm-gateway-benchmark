# Benchmark report — `nexus-550-nonstream-hooksoff-bodieson`

- profile: `nonstream-550`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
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
| nexus | 39033.0 | 100.0 | 172 | 37 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 641592 | 42772.8 | 100.0 | 1 | 2 | 5 | 12 | 1 |
| 2 | c100 | 521158 | 34743.9 | 100.0 | 2 | 9 | 19 | 37 | 2 |
| 3 | c200 | 419642 | 27976.1 | 100.0 | 4 | 25 | 44 | 93 | 4 |
| 4 | c400 | 463026 | 30868.4 | 100.0 | 8 | 40 | 63 | 100 | 8 |
| 5 | c800 | 1704282 | 37872.9 | 100.0 | 17 | 52 | 79 | 132 | 17 |
| 6 | c1200 | 1688495 | 37522.1 | 100.0 | 27 | 68 | 103 | 164 | 27 |
| 7 | c1600 | 1756487 | 39033.0 | 100.0 | 38 | 74 | 172 | 482 | 37 |

