# Benchmark report — `portkey-12k-stream`

- profile: `stream`  ·  stages: `50:30s,100:30s,200:60s,400:60s,800:60s`  ·  nexus hooks: `off`
- gateways: `portkey`
- mock upstream: shared (id `chatcmpl-mock`); all gateways forward to it over the private subnet
- **comparison metric: per-gateway TTFT** — the shared mock's upstream latency
  is common to every gateway, so it cancels in the gateway-to-gateway TTFT delta.

## Generator health (data validity gate)

If any row is INVALID the load generator (not the gateway) was the bottleneck —
those numbers don't count; raise `ulimit -n` on the loadtest box and re-run.

| gateway | verdict |
|---------|---------|
| portkey | OK (fd_limit=1048576) |

## Headline (peak stage)

| gateway | rps | ok% | lat_p99 ms | ttft_p95 ms |
|---------|----:|----:|-----------:|------------:|
| portkey | 3040.0 | 100.0 | 312 | 271 |

## portkey

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 32933 | 1646.7 | 100.0 | 30 | 33 | 37 | 50 | 30 |
| 2 | c100 | 56615 | 2830.8 | 100.0 | 34 | 44 | 54 | 76 | 34 |
| 3 | c200 | 152128 | 3042.6 | 100.0 | 65 | 81 | 107 | 139 | 65 |
| 4 | c400 | 152992 | 3059.8 | 100.0 | 133 | 150 | 175 | 205 | 133 |
| 5 | c800 | 151999 | 3040.0 | 100.0 | 271 | 290 | 312 | 345 | 271 |

