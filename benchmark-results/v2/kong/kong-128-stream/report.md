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
| kong | 9637.2 | 100.0 | 633 | 120 |

## kong

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 96512 | 6434.1 | 100.0 | 3 | 33 | 86 | 118 | 3 |
| 2 | c100 | 111274 | 7418.3 | 100.0 | 5 | 67 | 118 | 156 | 4 |
| 3 | c200 | 123619 | 8241.3 | 100.0 | 8 | 105 | 153 | 194 | 7 |
| 4 | c400 | 134534 | 8968.9 | 100.0 | 25 | 144 | 199 | 240 | 24 |
| 5 | c800 | 421796 | 9373.2 | 100.0 | 66 | 240 | 323 | 409 | 65 |
| 6 | c1200 | 428882 | 9530.7 | 100.0 | 89 | 380 | 526 | 657 | 88 |
| 7 | c1600 | 433676 | 9637.2 | 100.0 | 121 | 493 | 633 | 723 | 120 |

