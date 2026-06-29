# Benchmark report — `nexus-12k-stream-hookson-bodieson`

- profile: `stream`  ·  stages: `50:30s,100:30s,200:60s,400:60s,800:60s`  ·  nexus hooks: `on`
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
| nexus | 4598.0 | 100.0 | 239 | 169 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 89069 | 4453.4 | 100.0 | 10 | 20 | 29 | 43 | 10 |
| 2 | c100 | 85702 | 4285.1 | 100.0 | 22 | 36 | 57 | 107 | 22 |
| 3 | c200 | 225789 | 4515.8 | 100.0 | 43 | 57 | 73 | 118 | 43 |
| 4 | c400 | 228698 | 4574.0 | 100.0 | 85 | 111 | 133 | 164 | 85 |
| 5 | c800 | 229899 | 4598.0 | 100.0 | 170 | 209 | 239 | 308 | 169 |

