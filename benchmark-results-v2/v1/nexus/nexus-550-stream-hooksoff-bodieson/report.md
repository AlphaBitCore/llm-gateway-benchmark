# Benchmark report — `nexus-550-stream-hooksoff-bodieson`

- profile: `stream-550`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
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
| nexus | 9086.3 | 100.0 | 780 | 125 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 135520 | 9034.7 | 100.0 | 5 | 11 | 17 | 27 | 4 |
| 2 | c100 | 141068 | 9404.5 | 100.0 | 8 | 26 | 43 | 66 | 7 |
| 3 | c200 | 123170 | 8211.3 | 100.0 | 17 | 70 | 121 | 173 | 14 |
| 4 | c400 | 140307 | 9353.8 | 100.0 | 29 | 129 | 219 | 314 | 26 |
| 5 | c800 | 415941 | 9243.1 | 100.0 | 62 | 269 | 425 | 596 | 58 |
| 6 | c1200 | 412115 | 9158.1 | 100.0 | 100 | 378 | 551 | 735 | 93 |
| 7 | c1600 | 408883 | 9086.3 | 100.0 | 132 | 511 | 780 | 1077 | 125 |

