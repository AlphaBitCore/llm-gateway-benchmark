# Benchmark report — `bifrost-550-nonstream`

- profile: `nonstream-550`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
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
| bifrost | 22551.7 | 100.0 | 172 | 64 |

## bifrost

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 377090 | 25139.3 | 100.0 | 2 | 4 | 7 | 14 | 2 |
| 2 | c100 | 378785 | 25252.3 | 100.0 | 3 | 10 | 17 | 27 | 3 |
| 3 | c200 | 367444 | 24496.3 | 100.0 | 6 | 22 | 36 | 53 | 6 |
| 4 | c400 | 342639 | 22842.6 | 100.0 | 13 | 46 | 67 | 94 | 13 |
| 5 | c800 | 1055768 | 23461.5 | 100.0 | 30 | 74 | 105 | 165 | 30 |
| 6 | c1200 | 1027020 | 22822.7 | 100.0 | 48 | 101 | 148 | 219 | 48 |
| 7 | c1600 | 1014828 | 22551.7 | 100.0 | 64 | 128 | 172 | 236 | 64 |

