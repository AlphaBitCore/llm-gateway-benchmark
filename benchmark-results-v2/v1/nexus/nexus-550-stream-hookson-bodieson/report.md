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
| nexus | 8027.6 | 100.0 | 874 | 142 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 136770 | 9118.0 | 100.0 | 4 | 12 | 19 | 30 | 4 |
| 2 | c100 | 139574 | 9304.9 | 100.0 | 8 | 28 | 45 | 79 | 8 |
| 3 | c200 | 137118 | 9141.2 | 100.0 | 13 | 71 | 119 | 173 | 13 |
| 4 | c400 | 137063 | 9137.5 | 100.0 | 24 | 165 | 269 | 353 | 23 |
| 5 | c800 | 398220 | 8849.3 | 100.0 | 54 | 306 | 563 | 891 | 53 |
| 6 | c1200 | 346294 | 7695.4 | 100.0 | 111 | 482 | 752 | 1010 | 110 |
| 7 | c1600 | 361240 | 8027.6 | 100.0 | 143 | 592 | 874 | 1249 | 142 |

