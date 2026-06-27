# Benchmark report — `bifrost-128-stream`

- profile: `stream-128`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
- gateways: `bifrost`
- mock upstream: shared (id `chatcmpl-mock`); all gateways forward to it over the private subnet
- **comparison metric: per-gateway TTFT** — the shared mock's upstream latency
  is common to every gateway, so it cancels in the gateway-to-gateway TTFT delta.

## Generator health (data validity gate)

If any row is INVALID the load generator (not the gateway) was the bottleneck —
those numbers don't count; raise `ulimit -n` on the loadtest box and re-run.

| gateway | verdict |
|---------|---------|
| bifrost | OK (fd_limit=1048576) |

## Headline (peak stage)

| gateway | rps | ok% | lat_p99 ms | ttft_p95 ms |
|---------|----:|----:|-----------:|------------:|
| bifrost | 3643.3 | 100.0 | 1708 | 229 |

## bifrost

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 53641 | 3576.1 | 100.0 | 10 | 41 | 58 | 81 | 8 |
| 2 | c100 | 54344 | 3622.9 | 100.0 | 19 | 81 | 122 | 177 | 16 |
| 3 | c200 | 54317 | 3621.1 | 100.0 | 35 | 166 | 236 | 337 | 31 |
| 4 | c400 | 54547 | 3636.5 | 100.0 | 72 | 323 | 462 | 641 | 64 |
| 5 | c800 | 163598 | 3635.5 | 100.0 | 139 | 645 | 879 | 1217 | 122 |
| 6 | c1200 | 162293 | 3606.5 | 100.0 | 216 | 985 | 1282 | 1774 | 187 |
| 7 | c1600 | 163948 | 3643.3 | 100.0 | 255 | 1290 | 1708 | 2253 | 229 |

