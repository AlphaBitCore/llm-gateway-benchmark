# Benchmark report — `bifrost-128-stream`

- profile: `stream-128`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
- gateways: `bifrost`
- mock upstream: shared (id `chatcmpl-mock`); all gateways forward to it over the private subnet
- **comparison metric: per-gateway TTFT** — the shared mock's upstream latency
  is common to every gateway, so it cancels in the gateway-to-gateway TTFT delta.

## Generator health (data validity gate)

If any row is INVALID the load generator (not the gateway) was the bottleneck —
those numbers don't count; raise `ulimit -n` on the loadtest box and re-run.

| gateway | verdict |
|---------|---------|
| bifrost | OK (fd_limit=1048576) |

## Headline (peak stage)

| gateway | rps | ok% | lat_p99 ms | ttft_p95 ms |
|---------|----:|----:|-----------:|------------:|
| bifrost | 3647.2 | 100.0 | 1774 | 225 |

## bifrost

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 53576 | 3571.7 | 100.0 | 10 | 41 | 60 | 94 | 8 |
| 2 | c100 | 53557 | 3570.5 | 100.0 | 19 | 85 | 124 | 180 | 16 |
| 3 | c200 | 54546 | 3636.4 | 100.0 | 37 | 160 | 220 | 310 | 33 |
| 4 | c400 | 52997 | 3533.1 | 100.0 | 77 | 331 | 468 | 637 | 69 |
| 5 | c800 | 162484 | 3610.8 | 100.0 | 149 | 649 | 874 | 1225 | 133 |
| 6 | c1200 | 161513 | 3589.2 | 100.0 | 211 | 989 | 1307 | 1782 | 186 |
| 7 | c1600 | 164126 | 3647.2 | 100.0 | 253 | 1339 | 1774 | 2449 | 225 |

