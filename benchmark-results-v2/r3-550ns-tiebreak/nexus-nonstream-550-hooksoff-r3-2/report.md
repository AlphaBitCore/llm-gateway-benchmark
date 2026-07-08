# Benchmark report — `nexus-nonstream-550-hooksoff-r3-2`

- profile: `nonstream-550`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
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
| nexus | 36363.1 | 100.0 | 147 | 38 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 702717 | 46847.8 | 100.0 | 1 | 2 | 4 | 10 | 1 |
| 2 | c100 | 684083 | 45605.5 | 100.0 | 2 | 6 | 11 | 22 | 2 |
| 3 | c200 | 701548 | 46769.9 | 100.0 | 3 | 12 | 22 | 42 | 3 |
| 4 | c400 | 703088 | 46872.5 | 100.0 | 6 | 23 | 38 | 66 | 6 |
| 5 | c800 | 1709556 | 37990.1 | 100.0 | 17 | 52 | 79 | 125 | 17 |
| 6 | c1200 | 1940430 | 43120.7 | 100.0 | 24 | 61 | 91 | 142 | 24 |
| 7 | c1600 | 1636338 | 36363.1 | 100.0 | 38 | 95 | 147 | 242 | 38 |

