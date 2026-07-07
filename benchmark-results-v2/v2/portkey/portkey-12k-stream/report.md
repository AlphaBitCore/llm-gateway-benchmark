# Benchmark report — `portkey-12k-stream`

- profile: `stream`  ·  stages: `50:30s,100:30s,200:60s,400:60s,800:60s`  ·  nexus hooks: `off`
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
| portkey | 3013.4 | 100.0 | 304 | 265 |

## portkey

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 33063 | 1653.2 | 100.0 | 30 | 33 | 39 | 56 | 30 |
| 2 | c100 | 57780 | 2889.0 | 100.0 | 34 | 42 | 51 | 72 | 34 |
| 3 | c200 | 151195 | 3023.9 | 100.0 | 65 | 79 | 105 | 137 | 65 |
| 4 | c400 | 150743 | 3014.9 | 100.0 | 132 | 148 | 170 | 203 | 132 |
| 5 | c800 | 150670 | 3013.4 | 100.0 | 265 | 284 | 304 | 339 | 265 |

