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
| litellm | 207.8 | 100.0 | 4735 | 3842 |

## litellm

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 4400 | 220.0 | 100.0 | 142 | 1561 | 1839 | 1847 | 142 |
| 2 | c100 | 4351 | 217.6 | 100.0 | 351 | 1888 | 2154 | 2187 | 351 |
| 3 | c200 | 10699 | 214.0 | 100.0 | 707 | 2548 | 2859 | 2892 | 707 |
| 4 | c400 | 10521 | 210.4 | 100.0 | 1806 | 2892 | 3187 | 3236 | 1806 |
| 5 | c800 | 10388 | 207.8 | 100.0 | 3842 | 4538 | 4735 | 4932 | 3842 |

