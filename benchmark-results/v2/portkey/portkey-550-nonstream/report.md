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
| portkey | 9042.1 | 100.0 | 262 | 170 |

## portkey

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 140286 | 9352.4 | 100.0 | 4 | 14 | 21 | 65 | 4 |
| 2 | c100 | 144843 | 9656.2 | 100.0 | 9 | 22 | 37 | 80 | 9 |
| 3 | c200 | 143042 | 9536.1 | 100.0 | 17 | 35 | 66 | 101 | 17 |
| 4 | c400 | 140291 | 9352.7 | 100.0 | 40 | 66 | 111 | 130 | 40 |
| 5 | c800 | 412202 | 9160.0 | 100.0 | 84 | 128 | 162 | 184 | 84 |
| 6 | c1200 | 413279 | 9184.0 | 100.0 | 125 | 182 | 212 | 237 | 125 |
| 7 | c1600 | 406895 | 9042.1 | 100.0 | 170 | 233 | 262 | 296 | 170 |

