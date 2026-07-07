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
| litellm | 207.3 | 100.0 | 4440 | 3793 |

## litellm

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 4380 | 219.0 | 100.0 | 141 | 1061 | 1331 | 1356 | 141 |
| 2 | c100 | 4378 | 218.9 | 100.0 | 347 | 1266 | 1528 | 1577 | 347 |
| 3 | c200 | 10704 | 214.1 | 100.0 | 571 | 2302 | 2417 | 2449 | 571 |
| 4 | c400 | 10517 | 210.3 | 100.0 | 1790 | 2679 | 2761 | 2761 | 1790 |
| 5 | c800 | 10366 | 207.3 | 100.0 | 3793 | 4342 | 4440 | 4702 | 3793 |

