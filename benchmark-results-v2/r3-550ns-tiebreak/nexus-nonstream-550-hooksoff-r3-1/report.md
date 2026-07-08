# Benchmark report — `nexus-nonstream-550-hooksoff-r3-1`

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
| nexus | 41328.0 | 100.0 | 122 | 34 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 647353 | 43156.9 | 100.0 | 1 | 2 | 5 | 12 | 1 |
| 2 | c100 | 692731 | 46182.1 | 100.0 | 2 | 5 | 11 | 25 | 2 |
| 3 | c200 | 705481 | 47032.1 | 100.0 | 3 | 12 | 21 | 37 | 3 |
| 4 | c400 | 702317 | 46821.1 | 100.0 | 6 | 23 | 38 | 62 | 6 |
| 5 | c800 | 1913662 | 42525.8 | 100.0 | 15 | 45 | 68 | 112 | 15 |
| 6 | c1200 | 1920422 | 42676.0 | 100.0 | 24 | 63 | 93 | 161 | 24 |
| 7 | c1600 | 1859761 | 41328.0 | 100.0 | 34 | 83 | 122 | 191 | 34 |

