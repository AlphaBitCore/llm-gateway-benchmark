# Benchmark report — `nexus-128-stream-hooksoff-bodieson`

- profile: `stream-128`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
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
| nexus | 11646.0 | 100.0 | 526 | 108 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 174436 | 11629.1 | 100.0 | 4 | 9 | 14 | 24 | 3 |
| 2 | c100 | 179342 | 11956.1 | 100.0 | 6 | 21 | 34 | 54 | 5 |
| 3 | c200 | 179083 | 11938.9 | 100.0 | 12 | 46 | 77 | 125 | 11 |
| 4 | c400 | 177888 | 11859.2 | 100.0 | 23 | 98 | 164 | 260 | 22 |
| 5 | c800 | 534537 | 11878.6 | 100.0 | 52 | 183 | 284 | 435 | 50 |
| 6 | c1200 | 531211 | 11804.7 | 100.0 | 81 | 260 | 400 | 559 | 79 |
| 7 | c1600 | 524072 | 11646.0 | 100.0 | 111 | 345 | 526 | 711 | 108 |

