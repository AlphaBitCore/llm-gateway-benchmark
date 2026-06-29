# Benchmark report — `kong-550-nonstream`

- profile: `nonstream-550`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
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
| kong | 19247.3 | 100.0 | 173 | 72 |

## kong

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 215687 | 14379.1 | 100.0 | 3 | 5 | 19 | 33 | 3 |
| 2 | c100 | 245576 | 16371.7 | 100.0 | 5 | 11 | 34 | 60 | 5 |
| 3 | c200 | 265977 | 17731.8 | 100.0 | 10 | 19 | 63 | 81 | 10 |
| 4 | c400 | 278088 | 18539.2 | 100.0 | 19 | 37 | 86 | 92 | 19 |
| 5 | c800 | 856111 | 19024.7 | 100.0 | 35 | 101 | 118 | 127 | 35 |
| 6 | c1200 | 856935 | 19043.0 | 100.0 | 54 | 130 | 148 | 163 | 54 |
| 7 | c1600 | 866127 | 19247.3 | 100.0 | 72 | 156 | 173 | 187 | 72 |

