# Benchmark report — `portkey-550-nonstream`

- profile: `nonstream-550`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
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
| portkey | 9059.3 | 100.0 | 263 | 170 |

## portkey

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 139928 | 9328.5 | 100.0 | 4 | 15 | 21 | 66 | 4 |
| 2 | c100 | 143872 | 9591.5 | 100.0 | 9 | 21 | 33 | 80 | 9 |
| 3 | c200 | 144184 | 9612.3 | 100.0 | 18 | 33 | 66 | 98 | 18 |
| 4 | c400 | 140078 | 9338.5 | 100.0 | 40 | 64 | 110 | 130 | 40 |
| 5 | c800 | 411713 | 9149.2 | 100.0 | 84 | 129 | 162 | 185 | 84 |
| 6 | c1200 | 414853 | 9219.0 | 100.0 | 124 | 181 | 211 | 240 | 124 |
| 7 | c1600 | 407668 | 9059.3 | 100.0 | 170 | 233 | 263 | 290 | 170 |

