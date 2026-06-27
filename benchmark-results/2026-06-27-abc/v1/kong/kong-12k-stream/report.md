# Benchmark report — `kong-12k-stream`

- profile: `stream`  ·  stages: `50:30s,100:30s,200:60s,400:60s,800:60s`  ·  nexus hooks: `off`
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
| kong | 8147.1 | 100.0 | 413 | 80 |

## kong

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 127747 | 6387.4 | 100.0 | 5 | 24 | 60 | 97 | 4 |
| 2 | c100 | 147901 | 7395.1 | 100.0 | 6 | 54 | 100 | 161 | 6 |
| 3 | c200 | 395031 | 7900.6 | 100.0 | 12 | 94 | 140 | 188 | 11 |
| 4 | c400 | 404721 | 8094.4 | 100.0 | 31 | 146 | 207 | 347 | 31 |
| 5 | c800 | 407355 | 8147.1 | 100.0 | 81 | 273 | 413 | 559 | 80 |

