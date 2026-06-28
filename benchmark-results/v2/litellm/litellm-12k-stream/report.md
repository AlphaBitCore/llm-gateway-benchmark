# Benchmark report — `litellm-12k-stream`

- profile: `stream`  ·  stages: `50:30s,100:30s,200:60s,400:60s,800:60s`  ·  nexus hooks: `off`
- gateways: `litellm`
- mock upstream: shared (id `chatcmpl-mock`); all gateways forward to it over the private subnet
- **comparison metric: per-gateway TTFT** — the shared mock's upstream latency
  is common to every gateway, so it cancels in the gateway-to-gateway TTFT delta.

## Generator health (data validity gate)

If any row is INVALID the load generator (not the gateway) was the bottleneck —
those numbers don't count; raise `ulimit -n` on the loadtest box and re-run.

| gateway | verdict |
|---------|---------|
| litellm | OK (fd_limit=1048576) |

## Headline (peak stage)

| gateway | rps | ok% | lat_p99 ms | ttft_p95 ms |
|---------|----:|----:|-----------:|------------:|
| litellm | 210.7 | 100.0 | 4407 | 3760 |

## litellm

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 4431 | 221.6 | 100.0 | 72 | 1042 | 1282 | 1315 | 72 |
| 2 | c100 | 4390 | 219.5 | 100.0 | 417 | 1249 | 1511 | 1536 | 417 |
| 3 | c200 | 10784 | 215.7 | 100.0 | 834 | 1913 | 2171 | 2248 | 834 |
| 4 | c400 | 10644 | 212.9 | 100.0 | 1806 | 2843 | 3121 | 3138 | 1806 |
| 5 | c800 | 10537 | 210.7 | 100.0 | 3760 | 4309 | 4407 | 4604 | 3760 |

