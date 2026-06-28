# Benchmark report — `nexus-12k-nonstream-hooksoff-bodieson`

- profile: `nonstream`  ·  stages: `50:30s,100:30s,200:60s,400:60s,800:60s`  ·  nexus hooks: `off`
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
| nexus | 12332.6 | 100.0 | 229 | 61 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 282078 | 14103.9 | 100.0 | 3 | 8 | 11 | 17 | 3 |
| 2 | c100 | 239410 | 11970.5 | 100.0 | 6 | 24 | 43 | 76 | 6 |
| 3 | c200 | 702795 | 14055.9 | 100.0 | 8 | 46 | 73 | 126 | 8 |
| 4 | c400 | 658296 | 13165.9 | 100.0 | 22 | 84 | 138 | 231 | 22 |
| 5 | c800 | 616630 | 12332.6 | 100.0 | 61 | 150 | 229 | 551 | 61 |

