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
| portkey | 2987.6 | 100.0 | 596 | 547 |

## portkey

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 24508 | 1633.9 | 100.0 | 30 | 33 | 37 | 46 | 30 |
| 2 | c100 | 39228 | 2615.2 | 100.0 | 37 | 49 | 57 | 74 | 37 |
| 3 | c200 | 44676 | 2978.4 | 100.0 | 65 | 87 | 108 | 167 | 65 |
| 4 | c400 | 44872 | 2991.5 | 100.0 | 135 | 156 | 176 | 234 | 135 |
| 5 | c800 | 134213 | 2982.5 | 100.0 | 273 | 298 | 318 | 372 | 273 |
| 6 | c1200 | 130898 | 2908.8 | 100.0 | 419 | 450 | 468 | 523 | 419 |
| 7 | c1600 | 134444 | 2987.6 | 100.0 | 547 | 575 | 596 | 649 | 547 |

