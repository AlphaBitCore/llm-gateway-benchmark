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
| nexus | 40190.0 | 100.0 | 127 | 37 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 634973 | 42331.5 | 100.0 | 1 | 2 | 5 | 13 | 1 |
| 2 | c100 | 557422 | 37161.5 | 100.0 | 2 | 9 | 18 | 33 | 2 |
| 3 | c200 | 474122 | 31608.1 | 100.0 | 4 | 22 | 39 | 67 | 3 |
| 4 | c400 | 520666 | 34711.1 | 100.0 | 8 | 34 | 57 | 103 | 8 |
| 5 | c800 | 1626160 | 36136.9 | 100.0 | 18 | 54 | 82 | 136 | 18 |
| 6 | c1200 | 1569690 | 34882.0 | 100.0 | 30 | 74 | 109 | 168 | 29 |
| 7 | c1600 | 1808548 | 40190.0 | 100.0 | 37 | 71 | 127 | 325 | 37 |

