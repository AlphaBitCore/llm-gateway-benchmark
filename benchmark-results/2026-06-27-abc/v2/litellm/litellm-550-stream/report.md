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
| litellm | 101.8 | 100.0 | 16613 | 14385 |

## litellm

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 1609 | 107.3 | 100.0 | 425 | 993 | 1241 | 1266 | 425 |
| 2 | c100 | 1599 | 106.6 | 100.0 | 956 | 1257 | 1405 | 1413 | 956 |
| 3 | c200 | 1571 | 104.7 | 100.0 | 1880 | 2548 | 2728 | 2738 | 1880 |
| 4 | c400 | 1576 | 105.1 | 100.0 | 3842 | 4309 | 4407 | 4538 | 3842 |
| 5 | c800 | 4682 | 104.0 | 100.0 | 7750 | 8077 | 8241 | 8530 | 7750 |
| 6 | c1200 | 4627 | 102.8 | 100.0 | 11567 | 12222 | 12812 | 14975 | 11567 |
| 7 | c1600 | 4579 | 101.8 | 100.0 | 14385 | 16089 | 16613 | 18416 | 14385 |

