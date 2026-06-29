# Benchmark report — `nexus-550-nonstream-hookson-bodieson`

- profile: `nonstream-550`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `on`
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
| nexus | 24413.3 | 100.0 | 167 | 60 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 433868 | 28924.5 | 100.0 | 1 | 4 | 8 | 18 | 1 |
| 2 | c100 | 394946 | 26329.7 | 100.0 | 3 | 11 | 20 | 34 | 3 |
| 3 | c200 | 310478 | 20698.5 | 100.0 | 6 | 32 | 55 | 92 | 6 |
| 4 | c400 | 299802 | 19986.8 | 100.0 | 14 | 58 | 92 | 143 | 14 |
| 5 | c800 | 993810 | 22084.7 | 100.0 | 31 | 84 | 123 | 193 | 30 |
| 6 | c1200 | 1095682 | 24348.5 | 100.0 | 43 | 101 | 143 | 210 | 43 |
| 7 | c1600 | 1098599 | 24413.3 | 100.0 | 60 | 120 | 167 | 294 | 60 |

