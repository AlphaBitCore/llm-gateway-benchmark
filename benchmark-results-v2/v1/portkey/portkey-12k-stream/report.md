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
| portkey | 3078.7 | 100.0 | 300 | 261 |

## portkey

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 33132 | 1656.6 | 100.0 | 30 | 33 | 41 | 63 | 30 |
| 2 | c100 | 57522 | 2876.1 | 100.0 | 34 | 43 | 52 | 71 | 34 |
| 3 | c200 | 152481 | 3049.6 | 100.0 | 64 | 78 | 105 | 137 | 64 |
| 4 | c400 | 146813 | 2936.3 | 100.0 | 136 | 153 | 178 | 212 | 135 |
| 5 | c800 | 153937 | 3078.7 | 100.0 | 261 | 280 | 300 | 333 | 261 |

