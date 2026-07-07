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
| nexus | 13193.4 | 100.0 | 505 | 92 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 212894 | 14192.9 | 100.0 | 3 | 8 | 14 | 23 | 3 |
| 2 | c100 | 206786 | 13785.7 | 100.0 | 5 | 19 | 31 | 45 | 5 |
| 3 | c200 | 198803 | 13253.5 | 100.0 | 9 | 48 | 77 | 121 | 9 |
| 4 | c400 | 219856 | 14657.1 | 100.0 | 18 | 80 | 139 | 222 | 18 |
| 5 | c800 | 648103 | 14402.3 | 100.0 | 41 | 151 | 265 | 402 | 41 |
| 6 | c1200 | 564048 | 12534.4 | 100.0 | 70 | 278 | 450 | 674 | 70 |
| 7 | c1600 | 593702 | 13193.4 | 100.0 | 92 | 357 | 505 | 707 | 92 |

