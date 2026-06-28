# Benchmark report — `nexus-128-stream-hookson-bodieson`

- profile: `stream-128`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `on`
- gateways: `nexus`
- mock upstream: shared (id `chatcmpl-mock`); all gateways forward to it over the private subnet
- **comparison metric: per-gateway TTFT** — the shared mock's upstream latency
  is common to every gateway, so it cancels in the gateway-to-gateway TTFT delta.

## Generator health (data validity gate)

If any row is INVALID the load generator (not the gateway) was the bottleneck —
those numbers don't count; raise `ulimit -n` on the loadtest box and re-run.

| gateway | verdict |
|---------|---------|
| nexus | OK (fd_limit=1048576) |

## Headline (peak stage)

| gateway | rps | ok% | lat_p99 ms | ttft_p95 ms |
|---------|----:|----:|-----------:|------------:|
| nexus | 6831.1 | 100.0 | 1047 | 74 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 103724 | 6914.9 | 100.0 | 6 | 16 | 24 | 40 | 5 |
| 2 | c100 | 97762 | 6517.5 | 100.0 | 10 | 48 | 87 | 135 | 9 |
| 3 | c200 | 104465 | 6964.3 | 100.0 | 16 | 109 | 175 | 247 | 14 |
| 4 | c400 | 103267 | 6884.5 | 100.0 | 28 | 209 | 300 | 402 | 26 |
| 5 | c800 | 308642 | 6858.7 | 100.0 | 43 | 439 | 580 | 784 | 41 |
| 6 | c1200 | 302002 | 6711.2 | 100.0 | 60 | 629 | 801 | 1077 | 58 |
| 7 | c1600 | 307401 | 6831.1 | 100.0 | 77 | 788 | 1047 | 1470 | 74 |

