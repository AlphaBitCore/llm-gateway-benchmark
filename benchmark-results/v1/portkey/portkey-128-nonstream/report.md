# Benchmark report — `portkey-128-nonstream`

- profile: `nonstream-128`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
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
| portkey | 9585.2 | 100.0 | 265 | 167 |

## portkey

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 147004 | 9800.3 | 100.0 | 4 | 14 | 21 | 67 | 4 |
| 2 | c100 | 147535 | 9835.7 | 100.0 | 8 | 21 | 37 | 80 | 8 |
| 3 | c200 | 151291 | 10086.1 | 100.0 | 17 | 32 | 63 | 101 | 17 |
| 4 | c400 | 147434 | 9828.9 | 100.0 | 38 | 66 | 108 | 128 | 38 |
| 5 | c800 | 440321 | 9784.9 | 100.0 | 79 | 116 | 158 | 180 | 79 |
| 6 | c1200 | 439155 | 9759.0 | 100.0 | 118 | 173 | 204 | 231 | 118 |
| 7 | c1600 | 431335 | 9585.2 | 100.0 | 167 | 229 | 265 | 302 | 167 |

