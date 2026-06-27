# Benchmark report — `kong-550-stream`

- profile: `stream-550`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
- gateways: `kong`
- mock upstream: shared (id `chatcmpl-mock`); all gateways forward to it over the private subnet
- **comparison metric: per-gateway TTFT** — the shared mock's upstream latency
  is common to every gateway, so it cancels in the gateway-to-gateway TTFT delta.

## Generator health (data validity gate)

If any row is INVALID the load generator (not the gateway) was the bottleneck —
those numbers don't count; raise `ulimit -n` on the loadtest box and re-run.

| gateway | verdict |
|---------|---------|
| kong | OK (fd_limit=1048576) |

## Headline (peak stage)

| gateway | rps | ok% | lat_p99 ms | ttft_p95 ms |
|---------|----:|----:|-----------:|------------:|
| kong | 7114.1 | 100.0 | 907 | 150 |

## kong

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 80034 | 5335.6 | 100.0 | 4 | 44 | 91 | 122 | 3 |
| 2 | c100 | 90731 | 6048.7 | 100.0 | 6 | 80 | 124 | 164 | 4 |
| 3 | c200 | 97461 | 6497.4 | 100.0 | 11 | 122 | 166 | 207 | 9 |
| 4 | c400 | 103652 | 6910.1 | 100.0 | 31 | 192 | 273 | 351 | 29 |
| 5 | c800 | 317250 | 7050.0 | 100.0 | 78 | 372 | 592 | 748 | 75 |
| 6 | c1200 | 319547 | 7101.0 | 100.0 | 116 | 535 | 711 | 838 | 113 |
| 7 | c1600 | 320135 | 7114.1 | 100.0 | 153 | 690 | 907 | 1110 | 150 |

