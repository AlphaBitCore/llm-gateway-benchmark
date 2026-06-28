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
| bifrost | 1227.5 | 100.0 | 4899 | 604 |

## bifrost

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 18994 | 1266.3 | 100.0 | 28 | 105 | 148 | 214 | 20 |
| 2 | c100 | 19092 | 1272.8 | 100.0 | 47 | 212 | 304 | 400 | 32 |
| 3 | c200 | 18918 | 1261.2 | 100.0 | 125 | 437 | 575 | 776 | 73 |
| 4 | c400 | 18865 | 1257.7 | 100.0 | 242 | 920 | 1233 | 1954 | 151 |
| 5 | c800 | 55245 | 1227.7 | 100.0 | 499 | 1872 | 2482 | 3334 | 300 |
| 6 | c1200 | 55045 | 1223.2 | 100.0 | 727 | 2843 | 3924 | 5390 | 480 |
| 7 | c1600 | 55238 | 1227.5 | 100.0 | 879 | 3744 | 4899 | 6472 | 604 |

