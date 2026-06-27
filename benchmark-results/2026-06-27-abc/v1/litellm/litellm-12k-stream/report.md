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
| litellm | 210.4 | 100.0 | 4088 | 3793 |

## litellm

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 4432 | 221.6 | 100.0 | 206 | 1135 | 1389 | 1413 | 205 |
| 2 | c100 | 4393 | 219.7 | 100.0 | 351 | 1331 | 1585 | 1602 | 351 |
| 3 | c200 | 10814 | 216.3 | 100.0 | 842 | 1626 | 1880 | 1896 | 838 |
| 4 | c400 | 10650 | 213.0 | 100.0 | 1798 | 2351 | 2630 | 2679 | 1798 |
| 5 | c800 | 10521 | 210.4 | 100.0 | 3793 | 4039 | 4088 | 4309 | 3793 |

