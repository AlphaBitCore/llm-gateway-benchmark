# Benchmark report — `bifrost-550-stream`

- profile: `stream-550`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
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
| bifrost | 1253.3 | 100.0 | 4932 | 653 |

## bifrost

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 19498 | 1299.9 | 100.0 | 27 | 103 | 144 | 196 | 20 |
| 2 | c100 | 19700 | 1313.3 | 100.0 | 50 | 205 | 286 | 370 | 35 |
| 3 | c200 | 19169 | 1277.9 | 100.0 | 118 | 443 | 608 | 838 | 75 |
| 4 | c400 | 19356 | 1290.4 | 100.0 | 265 | 870 | 1159 | 1561 | 153 |
| 5 | c800 | 56520 | 1256.0 | 100.0 | 503 | 1806 | 2384 | 3105 | 364 |
| 6 | c1200 | 56190 | 1248.7 | 100.0 | 555 | 2925 | 3973 | 5259 | 288 |
| 7 | c1600 | 56400 | 1253.3 | 100.0 | 952 | 3760 | 4932 | 6472 | 653 |

