# Benchmark report — `nexus-128-nonstream-hookson-bodieson`

- profile: `nonstream-128`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `on`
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
| nexus | 25480.8 | 100.0 | 178 | 57 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 482590 | 32172.7 | 100.0 | 1 | 3 | 8 | 17 | 1 |
| 2 | c100 | 466010 | 31067.3 | 100.0 | 2 | 9 | 17 | 30 | 2 |
| 3 | c200 | 301815 | 20121.0 | 100.0 | 6 | 33 | 58 | 97 | 6 |
| 4 | c400 | 306361 | 20424.1 | 100.0 | 13 | 59 | 94 | 156 | 13 |
| 5 | c800 | 913992 | 20310.9 | 100.0 | 32 | 96 | 142 | 246 | 32 |
| 6 | c1200 | 1080842 | 24018.7 | 100.0 | 43 | 106 | 166 | 302 | 43 |
| 7 | c1600 | 1146636 | 25480.8 | 100.0 | 57 | 123 | 178 | 275 | 57 |

