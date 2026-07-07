# Benchmark report — `nexus-550-stream-hookson-bodieson`

- profile: `stream-550`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `on`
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
| nexus | 8732.5 | 100.0 | 825 | 129 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 137416 | 9161.1 | 100.0 | 4 | 12 | 19 | 30 | 4 |
| 2 | c100 | 134344 | 8956.3 | 100.0 | 8 | 30 | 46 | 75 | 8 |
| 3 | c200 | 137953 | 9196.9 | 100.0 | 14 | 68 | 120 | 176 | 13 |
| 4 | c400 | 136970 | 9131.3 | 100.0 | 25 | 151 | 265 | 396 | 25 |
| 5 | c800 | 401763 | 8928.1 | 100.0 | 57 | 298 | 474 | 698 | 57 |
| 6 | c1200 | 392228 | 8716.2 | 100.0 | 97 | 409 | 625 | 899 | 97 |
| 7 | c1600 | 392963 | 8732.5 | 100.0 | 130 | 555 | 825 | 1274 | 129 |

