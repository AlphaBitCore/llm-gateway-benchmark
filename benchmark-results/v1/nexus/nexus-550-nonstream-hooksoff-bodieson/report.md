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
| nexus | 40927.2 | 100.0 | 125 | 36 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 699806 | 46653.7 | 100.0 | 1 | 2 | 4 | 10 | 1 |
| 2 | c100 | 512580 | 34172.0 | 100.0 | 2 | 10 | 20 | 36 | 2 |
| 3 | c200 | 488456 | 32563.7 | 100.0 | 3 | 21 | 38 | 77 | 3 |
| 4 | c400 | 544107 | 36273.8 | 100.0 | 7 | 33 | 54 | 87 | 7 |
| 5 | c800 | 1651632 | 36702.9 | 100.0 | 17 | 53 | 82 | 138 | 17 |
| 6 | c1200 | 1733972 | 38532.7 | 100.0 | 27 | 66 | 103 | 170 | 27 |
| 7 | c1600 | 1841726 | 40927.2 | 100.0 | 36 | 73 | 125 | 370 | 36 |

