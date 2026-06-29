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
| portkey | 3145.3 | 100.0 | 1470 | 84 |

## portkey

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 23944 | 1596.3 | 100.0 | 31 | 36 | 40 | 46 | 30 |
| 2 | c100 | 39218 | 2614.5 | 100.0 | 37 | 51 | 61 | 78 | 36 |
| 3 | c200 | 46384 | 3092.3 | 100.0 | 62 | 94 | 119 | 164 | 61 |
| 4 | c400 | 47211 | 3147.4 | 100.0 | 83 | 252 | 300 | 368 | 83 |
| 5 | c800 | 141755 | 3150.1 | 100.0 | 84 | 637 | 682 | 756 | 83 |
| 6 | c1200 | 141909 | 3153.5 | 100.0 | 84 | 1026 | 1069 | 1143 | 84 |
| 7 | c1600 | 141538 | 3145.3 | 100.0 | 84 | 1413 | 1470 | 1528 | 84 |

