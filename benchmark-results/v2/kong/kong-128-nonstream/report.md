# Benchmark report — `kong-128-nonstream`

- profile: `nonstream-128`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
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
| kong | 21059.2 | 100.0 | 161 | 65 |

## kong

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 218460 | 14564.0 | 100.0 | 3 | 5 | 20 | 33 | 3 |
| 2 | c100 | 259828 | 17321.9 | 100.0 | 5 | 10 | 33 | 61 | 5 |
| 3 | c200 | 290476 | 19365.1 | 100.0 | 10 | 17 | 59 | 79 | 10 |
| 4 | c400 | 302629 | 20175.3 | 100.0 | 17 | 34 | 85 | 92 | 17 |
| 5 | c800 | 938246 | 20849.9 | 100.0 | 33 | 94 | 110 | 119 | 33 |
| 6 | c1200 | 937268 | 20828.2 | 100.0 | 49 | 123 | 138 | 152 | 49 |
| 7 | c1600 | 947666 | 21059.2 | 100.0 | 65 | 146 | 161 | 177 | 65 |

