# Benchmark report — `nexus-nonstream-550-hooksoff-r3-3`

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
| nexus | 41050.2 | 100.0 | 127 | 34 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 704012 | 46934.1 | 100.0 | 1 | 2 | 4 | 10 | 1 |
| 2 | c100 | 688232 | 45882.1 | 100.0 | 2 | 6 | 11 | 22 | 2 |
| 3 | c200 | 681294 | 45419.6 | 100.0 | 3 | 13 | 23 | 46 | 3 |
| 4 | c400 | 696447 | 46429.8 | 100.0 | 6 | 24 | 39 | 61 | 6 |
| 5 | c800 | 1897997 | 42177.7 | 100.0 | 16 | 46 | 68 | 107 | 16 |
| 6 | c1200 | 1922176 | 42715.0 | 100.0 | 24 | 62 | 91 | 156 | 24 |
| 7 | c1600 | 1847257 | 41050.2 | 100.0 | 34 | 83 | 127 | 203 | 34 |

