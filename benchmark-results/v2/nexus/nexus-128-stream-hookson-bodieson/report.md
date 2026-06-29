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
| nexus | 6951.5 | 100.0 | 265 | 229 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 113198 | 7546.5 | 100.0 | 6 | 14 | 21 | 32 | 5 |
| 2 | c100 | 101122 | 6741.5 | 100.0 | 14 | 23 | 36 | 69 | 13 |
| 3 | c200 | 104377 | 6958.5 | 100.0 | 28 | 38 | 45 | 58 | 27 |
| 4 | c400 | 104438 | 6962.5 | 100.0 | 56 | 68 | 77 | 117 | 56 |
| 5 | c800 | 315952 | 7021.2 | 100.0 | 112 | 128 | 145 | 160 | 112 |
| 6 | c1200 | 308282 | 6850.7 | 100.0 | 172 | 196 | 263 | 407 | 172 |
| 7 | c1600 | 312816 | 6951.5 | 100.0 | 229 | 251 | 265 | 280 | 229 |

