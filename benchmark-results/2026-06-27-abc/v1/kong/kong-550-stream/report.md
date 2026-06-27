# Benchmark report — `kong-550-stream`

- profile: `stream-550`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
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
| kong | 7065.8 | 100.0 | 1018 | 147 |

## kong

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 78266 | 5217.7 | 100.0 | 4 | 47 | 93 | 121 | 2 |
| 2 | c100 | 89884 | 5992.3 | 100.0 | 6 | 79 | 121 | 164 | 4 |
| 3 | c200 | 97932 | 6528.8 | 100.0 | 10 | 117 | 157 | 200 | 9 |
| 4 | c400 | 102177 | 6811.8 | 100.0 | 37 | 185 | 278 | 450 | 35 |
| 5 | c800 | 315125 | 7002.8 | 100.0 | 90 | 321 | 429 | 519 | 88 |
| 6 | c1200 | 317400 | 7053.3 | 100.0 | 119 | 530 | 690 | 829 | 117 |
| 7 | c1600 | 317959 | 7065.8 | 100.0 | 149 | 707 | 1018 | 1208 | 147 |

