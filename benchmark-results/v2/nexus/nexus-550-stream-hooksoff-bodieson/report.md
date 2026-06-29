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
| nexus | 7237.7 | 100.0 | 940 | 144 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 100023 | 6668.2 | 100.0 | 6 | 16 | 24 | 36 | 4 |
| 2 | c100 | 109102 | 7273.5 | 100.0 | 10 | 35 | 58 | 91 | 8 |
| 3 | c200 | 109256 | 7283.7 | 100.0 | 18 | 84 | 148 | 224 | 15 |
| 4 | c400 | 110070 | 7338.0 | 100.0 | 34 | 174 | 275 | 435 | 31 |
| 5 | c800 | 326293 | 7251.0 | 100.0 | 72 | 353 | 559 | 821 | 68 |
| 6 | c1200 | 325951 | 7243.4 | 100.0 | 102 | 543 | 801 | 1085 | 98 |
| 7 | c1600 | 325696 | 7237.7 | 100.0 | 149 | 670 | 940 | 1257 | 144 |

