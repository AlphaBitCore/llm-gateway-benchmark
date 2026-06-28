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
| portkey | 9023.3 | 100.0 | 263 | 170 |

## portkey

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 141634 | 9442.3 | 100.0 | 4 | 14 | 22 | 66 | 4 |
| 2 | c100 | 144185 | 9612.3 | 100.0 | 9 | 21 | 35 | 80 | 8 |
| 3 | c200 | 143973 | 9598.2 | 100.0 | 19 | 40 | 69 | 104 | 19 |
| 4 | c400 | 141754 | 9450.3 | 100.0 | 40 | 65 | 107 | 134 | 40 |
| 5 | c800 | 414860 | 9219.1 | 100.0 | 83 | 125 | 163 | 190 | 83 |
| 6 | c1200 | 413003 | 9177.8 | 100.0 | 125 | 181 | 212 | 242 | 125 |
| 7 | c1600 | 406048 | 9023.3 | 100.0 | 170 | 234 | 263 | 294 | 170 |

