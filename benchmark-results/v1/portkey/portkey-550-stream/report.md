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
| portkey | 3138.7 | 100.0 | 1479 | 84 |

## portkey

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 24060 | 1604.0 | 100.0 | 31 | 36 | 40 | 46 | 30 |
| 2 | c100 | 38875 | 2591.7 | 100.0 | 37 | 52 | 62 | 79 | 37 |
| 3 | c200 | 46245 | 3083.0 | 100.0 | 62 | 94 | 118 | 158 | 62 |
| 4 | c400 | 47000 | 3133.3 | 100.0 | 84 | 254 | 302 | 366 | 83 |
| 5 | c800 | 141296 | 3139.9 | 100.0 | 84 | 637 | 682 | 756 | 84 |
| 6 | c1200 | 141118 | 3136.0 | 100.0 | 84 | 1034 | 1085 | 1151 | 84 |
| 7 | c1600 | 141241 | 3138.7 | 100.0 | 84 | 1430 | 1479 | 1544 | 84 |

