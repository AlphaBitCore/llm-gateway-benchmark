# Benchmark report — `portkey-550-stream`

- profile: `stream-550`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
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
| portkey | 3021.0 | 100.0 | 588 | 543 |

## portkey

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 24452 | 1630.1 | 100.0 | 30 | 33 | 37 | 48 | 30 |
| 2 | c100 | 38673 | 2578.2 | 100.0 | 38 | 50 | 58 | 81 | 38 |
| 3 | c200 | 44457 | 2963.8 | 100.0 | 66 | 87 | 106 | 164 | 66 |
| 4 | c400 | 44980 | 2998.7 | 100.0 | 134 | 157 | 177 | 239 | 134 |
| 5 | c800 | 135443 | 3009.8 | 100.0 | 269 | 294 | 314 | 370 | 269 |
| 6 | c1200 | 135465 | 3010.3 | 100.0 | 407 | 433 | 454 | 505 | 407 |
| 7 | c1600 | 135947 | 3021.0 | 100.0 | 543 | 571 | 588 | 641 | 543 |

