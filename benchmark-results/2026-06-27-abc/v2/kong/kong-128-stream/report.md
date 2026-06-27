# Benchmark report — `kong-128-stream`

- profile: `stream-128`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
- gateways: `kong`
- mock upstream: shared (id `chatcmpl-mock`); all gateways forward to it over the private subnet
- **comparison metric: per-gateway TTFT** — the shared mock's upstream latency
  is common to every gateway, so it cancels in the gateway-to-gateway TTFT delta.

## Generator health (data validity gate)

If any row is INVALID the load generator (not the gateway) was the bottleneck —
those numbers don't count; raise `ulimit -n` on the loadtest box and re-run.

| gateway | verdict |
|---------|---------|
| kong | OK (fd_limit=1048576) |

## Headline (peak stage)

| gateway | rps | ok% | lat_p99 ms | ttft_p95 ms |
|---------|----:|----:|-----------:|------------:|
| kong | 11579.8 | 100.0 | 604 | 88 |

## kong

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 126327 | 8421.8 | 100.0 | 3 | 25 | 68 | 97 | 2 |
| 2 | c100 | 144058 | 9603.9 | 100.0 | 3 | 52 | 98 | 143 | 3 |
| 3 | c200 | 160184 | 10678.9 | 100.0 | 6 | 83 | 127 | 179 | 5 |
| 4 | c400 | 168518 | 11234.5 | 100.0 | 17 | 122 | 168 | 215 | 16 |
| 5 | c800 | 516880 | 11486.2 | 100.0 | 45 | 221 | 357 | 551 | 44 |
| 6 | c1200 | 520843 | 11574.3 | 100.0 | 72 | 329 | 503 | 649 | 71 |
| 7 | c1600 | 521089 | 11579.8 | 100.0 | 90 | 458 | 604 | 690 | 88 |

