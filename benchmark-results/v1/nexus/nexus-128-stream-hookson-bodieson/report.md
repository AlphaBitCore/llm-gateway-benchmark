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
| nexus | 6834.7 | 100.0 | 280 | 231 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 112698 | 7513.2 | 100.0 | 6 | 14 | 20 | 32 | 5 |
| 2 | c100 | 103670 | 6911.3 | 100.0 | 14 | 22 | 32 | 68 | 13 |
| 3 | c200 | 104403 | 6960.2 | 100.0 | 28 | 37 | 44 | 53 | 27 |
| 4 | c400 | 104343 | 6956.2 | 100.0 | 56 | 70 | 93 | 233 | 56 |
| 5 | c800 | 315069 | 7001.5 | 100.0 | 112 | 129 | 146 | 168 | 112 |
| 6 | c1200 | 308112 | 6846.9 | 100.0 | 173 | 197 | 249 | 376 | 172 |
| 7 | c1600 | 307563 | 6834.7 | 100.0 | 232 | 265 | 280 | 290 | 231 |

