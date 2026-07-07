# Benchmark report — `nexus-128-stream-hooksoff-bodieson`

- profile: `stream-128`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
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
| nexus | 12146.4 | 100.0 | 567 | 101 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 213940 | 14262.7 | 100.0 | 3 | 8 | 12 | 21 | 3 |
| 2 | c100 | 214723 | 14314.9 | 100.0 | 5 | 17 | 28 | 45 | 5 |
| 3 | c200 | 211662 | 14110.8 | 100.0 | 10 | 40 | 66 | 103 | 9 |
| 4 | c400 | 215465 | 14364.3 | 100.0 | 21 | 76 | 116 | 190 | 20 |
| 5 | c800 | 514504 | 11433.4 | 100.0 | 55 | 177 | 331 | 535 | 54 |
| 6 | c1200 | 654044 | 14534.3 | 100.0 | 67 | 204 | 359 | 486 | 66 |
| 7 | c1600 | 546587 | 12146.4 | 100.0 | 103 | 361 | 567 | 784 | 101 |

