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
| nexus | 8989.3 | 100.0 | 715 | 132 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 132879 | 8858.6 | 100.0 | 5 | 12 | 18 | 30 | 4 |
| 2 | c100 | 136163 | 9077.5 | 100.0 | 9 | 27 | 46 | 72 | 7 |
| 3 | c200 | 139318 | 9287.9 | 100.0 | 16 | 59 | 106 | 162 | 13 |
| 4 | c400 | 140557 | 9370.5 | 100.0 | 30 | 121 | 211 | 304 | 27 |
| 5 | c800 | 366699 | 8148.9 | 100.0 | 69 | 304 | 499 | 735 | 64 |
| 6 | c1200 | 415010 | 9222.4 | 100.0 | 100 | 364 | 551 | 760 | 93 |
| 7 | c1600 | 404519 | 8989.3 | 100.0 | 140 | 497 | 715 | 969 | 132 |

