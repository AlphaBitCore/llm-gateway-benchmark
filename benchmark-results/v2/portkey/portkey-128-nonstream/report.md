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
| portkey | 9683.1 | 100.0 | 252 | 160 |

## portkey

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 147722 | 9848.1 | 100.0 | 4 | 14 | 20 | 65 | 4 |
| 2 | c100 | 151888 | 10125.9 | 100.0 | 8 | 21 | 32 | 79 | 8 |
| 3 | c200 | 151950 | 10130.0 | 100.0 | 16 | 32 | 63 | 99 | 16 |
| 4 | c400 | 147636 | 9842.4 | 100.0 | 37 | 62 | 109 | 128 | 37 |
| 5 | c800 | 442542 | 9834.3 | 100.0 | 78 | 117 | 159 | 182 | 78 |
| 6 | c1200 | 438182 | 9737.4 | 100.0 | 118 | 173 | 204 | 230 | 118 |
| 7 | c1600 | 435738 | 9683.1 | 100.0 | 160 | 221 | 252 | 284 | 160 |

