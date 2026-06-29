# Benchmark report — `litellm-550-stream`

- profile: `stream-550`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
- gateways: `litellm`
- mock upstream: shared (id `chatcmpl-mock`); all gateways forward to it over the private subnet
- **comparison metric: per-gateway TTFT** — the shared mock's upstream latency
  is common to every gateway, so it cancels in the gateway-to-gateway TTFT delta.

## Generator health (data validity gate)

If any row is INVALID the load generator (not the gateway) was the bottleneck —
those numbers don't count; raise `ulimit -n` on the loadtest box and re-run.

| gateway | verdict |
|---------|---------|
| litellm | OK (fd_limit=1048576) |

## Headline (peak stage)

| gateway | rps | ok% | lat_p99 ms | ttft_p95 ms |
|---------|----:|----:|-----------:|------------:|
| litellm | 89.0 | 100.0 | 19726 | 15237 |

## litellm

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 1518 | 101.2 | 100.0 | 310 | 2068 | 2466 | 2728 | 310 |
| 2 | c100 | 1457 | 97.1 | 100.0 | 899 | 2204 | 2646 | 3049 | 899 |
| 3 | c200 | 1308 | 87.2 | 100.0 | 2171 | 4669 | 5063 | 5915 | 2171 |
| 4 | c400 | 1334 | 88.9 | 100.0 | 4407 | 6111 | 7258 | 7553 | 4407 |
| 5 | c800 | 4134 | 91.9 | 100.0 | 8552 | 10387 | 11764 | 12419 | 8552 |
| 6 | c1200 | 4126 | 91.7 | 100.0 | 12616 | 13861 | 14713 | 16613 | 12616 |
| 7 | c1600 | 4007 | 89.0 | 100.0 | 15303 | 18285 | 19726 | 21692 | 15237 |

