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
| nexus | 7260.7 | 100.0 | 924 | 151 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 100256 | 6683.7 | 100.0 | 6 | 16 | 24 | 42 | 4 |
| 2 | c100 | 108389 | 7225.9 | 100.0 | 11 | 35 | 57 | 89 | 8 |
| 3 | c200 | 109692 | 7312.8 | 100.0 | 19 | 81 | 136 | 190 | 16 |
| 4 | c400 | 109708 | 7313.9 | 100.0 | 33 | 180 | 304 | 476 | 30 |
| 5 | c800 | 327481 | 7277.4 | 100.0 | 70 | 355 | 543 | 846 | 66 |
| 6 | c1200 | 325565 | 7234.8 | 100.0 | 110 | 511 | 694 | 952 | 106 |
| 7 | c1600 | 326731 | 7260.7 | 100.0 | 156 | 629 | 924 | 1192 | 151 |

