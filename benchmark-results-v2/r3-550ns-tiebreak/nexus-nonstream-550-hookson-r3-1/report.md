# Benchmark report — `nexus-nonstream-550-hookson-r3-1`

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
| nexus | 22692.5 | 100.0 | 255 | 60 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 442829 | 29521.9 | 100.0 | 1 | 4 | 8 | 17 | 1 |
| 2 | c100 | 421678 | 28111.9 | 100.0 | 3 | 10 | 18 | 30 | 3 |
| 3 | c200 | 404033 | 26935.5 | 100.0 | 5 | 22 | 37 | 62 | 5 |
| 4 | c400 | 379593 | 25306.2 | 100.0 | 11 | 46 | 88 | 143 | 11 |
| 5 | c800 | 1029382 | 22875.2 | 100.0 | 28 | 86 | 132 | 223 | 28 |
| 6 | c1200 | 1173846 | 26085.5 | 100.0 | 40 | 102 | 158 | 251 | 40 |
| 7 | c1600 | 1021164 | 22692.5 | 100.0 | 60 | 154 | 255 | 435 | 60 |

