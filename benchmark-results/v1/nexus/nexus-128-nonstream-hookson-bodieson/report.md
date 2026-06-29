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
| nexus | 24150.2 | 100.0 | 204 | 59 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 485043 | 32336.2 | 100.0 | 1 | 3 | 8 | 16 | 1 |
| 2 | c100 | 457646 | 30509.7 | 100.0 | 2 | 9 | 18 | 30 | 2 |
| 3 | c200 | 332587 | 22172.5 | 100.0 | 5 | 30 | 57 | 99 | 5 |
| 4 | c400 | 332258 | 22150.5 | 100.0 | 13 | 52 | 84 | 132 | 13 |
| 5 | c800 | 1085553 | 24123.4 | 100.0 | 28 | 78 | 114 | 180 | 28 |
| 6 | c1200 | 1134916 | 25220.4 | 100.0 | 42 | 99 | 144 | 209 | 42 |
| 7 | c1600 | 1086758 | 24150.2 | 100.0 | 59 | 128 | 204 | 386 | 59 |

