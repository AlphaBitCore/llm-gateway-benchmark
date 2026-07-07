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
| bifrost | 3566.7 | 100.0 | 1634 | 246 |

## bifrost

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 52286 | 3485.7 | 100.0 | 10 | 42 | 62 | 92 | 8 |
| 2 | c100 | 51709 | 3447.3 | 100.0 | 20 | 88 | 130 | 192 | 16 |
| 3 | c200 | 52132 | 3475.5 | 100.0 | 35 | 177 | 247 | 353 | 31 |
| 4 | c400 | 50887 | 3392.5 | 100.0 | 71 | 355 | 513 | 727 | 62 |
| 5 | c800 | 157320 | 3496.0 | 100.0 | 144 | 682 | 932 | 1307 | 129 |
| 6 | c1200 | 158150 | 3514.4 | 100.0 | 229 | 1006 | 1323 | 1847 | 202 |
| 7 | c1600 | 160500 | 3566.7 | 100.0 | 280 | 1298 | 1634 | 2204 | 246 |

