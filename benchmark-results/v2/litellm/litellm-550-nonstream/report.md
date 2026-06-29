# Benchmark report — `litellm-550-nonstream`

- profile: `nonstream-550`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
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
| litellm | 1133.6 | 100.0 | 2044 | 1356 |

## litellm

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 17608 | 1173.9 | 100.0 | 39 | 111 | 129 | 150 | 38 |
| 2 | c100 | 17611 | 1174.1 | 100.0 | 72 | 184 | 203 | 499 | 72 |
| 3 | c200 | 18883 | 1258.9 | 100.0 | 150 | 271 | 316 | 657 | 150 |
| 4 | c400 | 18006 | 1200.4 | 100.0 | 331 | 407 | 760 | 866 | 331 |
| 5 | c800 | 50703 | 1126.7 | 100.0 | 674 | 1061 | 1290 | 1372 | 674 |
| 6 | c1200 | 53204 | 1182.3 | 100.0 | 956 | 1372 | 1503 | 1561 | 956 |
| 7 | c1600 | 51013 | 1133.6 | 100.0 | 1356 | 1880 | 2044 | 2187 | 1356 |

