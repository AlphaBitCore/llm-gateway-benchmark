# Benchmark report — `nexus-550-stream-hookson-bodieson`

- profile: `stream-550`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `on`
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
| nexus | 3783.3 | 100.0 | 468 | 421 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 57703 | 3846.9 | 100.0 | 13 | 19 | 28 | 43 | 11 |
| 2 | c100 | 57391 | 3826.1 | 100.0 | 26 | 34 | 44 | 79 | 24 |
| 3 | c200 | 57587 | 3839.1 | 100.0 | 51 | 61 | 69 | 91 | 50 |
| 4 | c400 | 56527 | 3768.5 | 100.0 | 103 | 123 | 137 | 149 | 102 |
| 5 | c800 | 175890 | 3908.7 | 100.0 | 203 | 220 | 241 | 253 | 201 |
| 6 | c1200 | 172850 | 3841.1 | 100.0 | 308 | 333 | 400 | 584 | 308 |
| 7 | c1600 | 170247 | 3783.3 | 100.0 | 421 | 450 | 468 | 484 | 421 |

