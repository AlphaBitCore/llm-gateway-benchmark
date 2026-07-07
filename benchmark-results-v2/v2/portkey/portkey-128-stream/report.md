# Benchmark report — `portkey-128-stream`

- profile: `stream-128`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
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
| portkey | 4308.2 | 100.0 | 413 | 376 |

## portkey

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 25581 | 1705.4 | 100.0 | 29 | 31 | 36 | 59 | 29 |
| 2 | c100 | 49373 | 3291.5 | 100.0 | 30 | 35 | 41 | 53 | 30 |
| 3 | c200 | 63332 | 4222.1 | 100.0 | 46 | 61 | 70 | 117 | 46 |
| 4 | c400 | 64922 | 4328.1 | 100.0 | 92 | 107 | 119 | 159 | 92 |
| 5 | c800 | 191326 | 4251.7 | 100.0 | 189 | 208 | 220 | 261 | 189 |
| 6 | c1200 | 190966 | 4243.7 | 100.0 | 286 | 306 | 321 | 359 | 286 |
| 7 | c1600 | 193871 | 4308.2 | 100.0 | 376 | 400 | 413 | 447 | 376 |

