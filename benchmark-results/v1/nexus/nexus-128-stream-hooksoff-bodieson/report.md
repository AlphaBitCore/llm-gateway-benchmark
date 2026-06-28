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
| nexus | 11053.9 | 100.0 | 551 | 114 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 168655 | 11243.7 | 100.0 | 4 | 9 | 15 | 23 | 3 |
| 2 | c100 | 173788 | 11585.9 | 100.0 | 7 | 21 | 36 | 56 | 6 |
| 3 | c200 | 177769 | 11851.3 | 100.0 | 12 | 47 | 77 | 119 | 11 |
| 4 | c400 | 177182 | 11812.1 | 100.0 | 23 | 99 | 154 | 229 | 22 |
| 5 | c800 | 463047 | 10289.9 | 100.0 | 55 | 232 | 374 | 535 | 54 |
| 6 | c1200 | 526874 | 11708.3 | 100.0 | 82 | 267 | 407 | 584 | 80 |
| 7 | c1600 | 497427 | 11053.9 | 100.0 | 116 | 374 | 551 | 764 | 114 |

