# Benchmark report — `nexus-nonstream-550-hookson-r3-2`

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
| nexus | 25663.7 | 100.0 | 202 | 54 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 437162 | 29144.1 | 100.0 | 1 | 4 | 8 | 17 | 1 |
| 2 | c100 | 421500 | 28100.0 | 100.0 | 3 | 10 | 18 | 31 | 3 |
| 3 | c200 | 405429 | 27028.6 | 100.0 | 5 | 22 | 35 | 60 | 5 |
| 4 | c400 | 395033 | 26335.5 | 100.0 | 11 | 43 | 77 | 134 | 11 |
| 5 | c800 | 1178673 | 26192.7 | 100.0 | 25 | 73 | 109 | 170 | 25 |
| 6 | c1200 | 1179977 | 26221.7 | 100.0 | 40 | 101 | 149 | 236 | 40 |
| 7 | c1600 | 1154867 | 25663.7 | 100.0 | 55 | 132 | 202 | 306 | 54 |

