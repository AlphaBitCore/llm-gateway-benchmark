# Benchmark report — `nexus-550-nonstream-hooksoff-bodieson`

- profile: `nonstream-550`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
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
| nexus | 35258.9 | 100.0 | 149 | 39 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 636946 | 42463.1 | 100.0 | 1 | 2 | 5 | 12 | 1 |
| 2 | c100 | 663907 | 44260.5 | 100.0 | 2 | 6 | 12 | 27 | 2 |
| 3 | c200 | 669193 | 44612.9 | 100.0 | 3 | 13 | 24 | 44 | 3 |
| 4 | c400 | 678622 | 45241.5 | 100.0 | 6 | 25 | 41 | 72 | 6 |
| 5 | c800 | 1886715 | 41927.0 | 100.0 | 16 | 46 | 67 | 105 | 16 |
| 6 | c1200 | 1856858 | 41263.5 | 100.0 | 25 | 64 | 95 | 151 | 25 |
| 7 | c1600 | 1586652 | 35258.9 | 100.0 | 39 | 99 | 149 | 232 | 39 |

