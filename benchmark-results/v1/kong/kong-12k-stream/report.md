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
| kong | 6932.5 | 100.0 | 413 | 98 |

## kong

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 102849 | 5142.4 | 100.0 | 6 | 31 | 77 | 115 | 5 |
| 2 | c100 | 116495 | 5824.8 | 100.0 | 8 | 71 | 125 | 166 | 8 |
| 3 | c200 | 317368 | 6347.4 | 100.0 | 16 | 115 | 170 | 237 | 15 |
| 4 | c400 | 337560 | 6751.2 | 100.0 | 42 | 168 | 226 | 331 | 42 |
| 5 | c800 | 346625 | 6932.5 | 100.0 | 99 | 271 | 413 | 666 | 98 |

