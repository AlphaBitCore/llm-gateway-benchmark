# Benchmark report — `nexus-128-nonstream-hooksoff-bodieson`

- profile: `nonstream-128`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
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
| nexus | 35584.9 | 100.0 | 165 | 41 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 667066 | 44471.1 | 100.0 | 1 | 2 | 6 | 14 | 1 |
| 2 | c100 | 415825 | 27721.7 | 100.0 | 2 | 13 | 24 | 44 | 2 |
| 3 | c200 | 520980 | 34732.0 | 100.0 | 3 | 20 | 36 | 62 | 3 |
| 4 | c400 | 562384 | 37492.3 | 100.0 | 7 | 32 | 53 | 86 | 7 |
| 5 | c800 | 1696061 | 37690.2 | 100.0 | 17 | 52 | 78 | 132 | 17 |
| 6 | c1200 | 1833000 | 40733.3 | 100.0 | 26 | 62 | 92 | 154 | 25 |
| 7 | c1600 | 1601319 | 35584.9 | 100.0 | 41 | 85 | 165 | 575 | 41 |

