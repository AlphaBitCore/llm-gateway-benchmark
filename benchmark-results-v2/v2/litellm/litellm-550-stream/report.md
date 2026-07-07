# Benchmark report — `litellm-550-stream`

- profile: `stream-550`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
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
| litellm | 100.8 | 100.0 | 18416 | 15303 |

## litellm

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 1575 | 105.0 | 100.0 | 292 | 2318 | 2580 | 2607 | 292 |
| 2 | c100 | 1576 | 105.1 | 100.0 | 580 | 3990 | 4211 | 4211 | 580 |
| 3 | c200 | 1561 | 104.1 | 100.0 | 1880 | 4440 | 4637 | 4866 | 1880 |
| 4 | c400 | 1544 | 102.9 | 100.0 | 4071 | 5849 | 6504 | 6996 | 4071 |
| 5 | c800 | 4601 | 102.2 | 100.0 | 7717 | 9339 | 10060 | 10584 | 7717 |
| 6 | c1200 | 4586 | 101.9 | 100.0 | 11698 | 12288 | 13337 | 14647 | 11698 |
| 7 | c1600 | 4537 | 100.8 | 100.0 | 15303 | 16613 | 18416 | 19071 | 15303 |

