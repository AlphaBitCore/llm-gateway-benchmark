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
| nexus | 6007.0 | 100.0 | 1085 | 177 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 98529 | 6568.6 | 100.0 | 6 | 16 | 24 | 40 | 4 |
| 2 | c100 | 107082 | 7138.8 | 100.0 | 11 | 35 | 61 | 101 | 8 |
| 3 | c200 | 107563 | 7170.9 | 100.0 | 18 | 85 | 152 | 234 | 16 |
| 4 | c400 | 107156 | 7143.7 | 100.0 | 38 | 169 | 273 | 402 | 34 |
| 5 | c800 | 322079 | 7157.3 | 100.0 | 76 | 347 | 505 | 686 | 72 |
| 6 | c1200 | 324060 | 7201.3 | 100.0 | 111 | 509 | 739 | 1010 | 107 |
| 7 | c1600 | 270314 | 6007.0 | 100.0 | 182 | 788 | 1085 | 1470 | 177 |

