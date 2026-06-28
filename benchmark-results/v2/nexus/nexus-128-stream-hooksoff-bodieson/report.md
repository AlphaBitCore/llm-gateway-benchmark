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
| nexus | 10089.2 | 100.0 | 653 | 120 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 174152 | 11610.1 | 100.0 | 4 | 9 | 14 | 25 | 3 |
| 2 | c100 | 174653 | 11643.5 | 100.0 | 7 | 21 | 34 | 63 | 6 |
| 3 | c200 | 177799 | 11853.3 | 100.0 | 12 | 48 | 80 | 122 | 11 |
| 4 | c400 | 176799 | 11786.6 | 100.0 | 23 | 99 | 158 | 263 | 22 |
| 5 | c800 | 526811 | 11706.9 | 100.0 | 53 | 182 | 290 | 415 | 52 |
| 6 | c1200 | 460318 | 10229.3 | 100.0 | 91 | 310 | 505 | 727 | 89 |
| 7 | c1600 | 454016 | 10089.2 | 100.0 | 122 | 429 | 653 | 891 | 120 |

