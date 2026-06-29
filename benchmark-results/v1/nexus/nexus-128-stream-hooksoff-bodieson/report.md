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
| nexus | 10994.1 | 100.0 | 547 | 114 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 171292 | 11419.5 | 100.0 | 4 | 9 | 14 | 24 | 3 |
| 2 | c100 | 177902 | 11860.1 | 100.0 | 7 | 21 | 35 | 53 | 5 |
| 3 | c200 | 183205 | 12213.7 | 100.0 | 12 | 45 | 75 | 112 | 11 |
| 4 | c400 | 181611 | 12107.4 | 100.0 | 23 | 97 | 158 | 245 | 21 |
| 5 | c800 | 469590 | 10435.3 | 100.0 | 57 | 217 | 345 | 535 | 55 |
| 6 | c1200 | 533235 | 11849.7 | 100.0 | 80 | 261 | 392 | 580 | 79 |
| 7 | c1600 | 494734 | 10994.1 | 100.0 | 116 | 374 | 547 | 793 | 114 |

