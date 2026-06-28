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
| portkey | 3110.5 | 100.0 | 1487 | 83 |

## portkey

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 23926 | 1595.1 | 100.0 | 31 | 36 | 40 | 46 | 30 |
| 2 | c100 | 38299 | 2553.3 | 100.0 | 38 | 53 | 64 | 81 | 37 |
| 3 | c200 | 45854 | 3056.9 | 100.0 | 62 | 95 | 121 | 160 | 62 |
| 4 | c400 | 46149 | 3076.6 | 100.0 | 84 | 260 | 304 | 376 | 83 |
| 5 | c800 | 138964 | 3088.1 | 100.0 | 84 | 653 | 702 | 772 | 83 |
| 6 | c1200 | 139940 | 3109.8 | 100.0 | 84 | 1042 | 1085 | 1159 | 84 |
| 7 | c1600 | 139971 | 3110.5 | 100.0 | 84 | 1438 | 1487 | 1552 | 83 |

