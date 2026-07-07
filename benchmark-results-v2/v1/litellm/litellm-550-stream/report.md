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
| litellm | 101.5 | 100.0 | 18285 | 15237 |

## litellm

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 1590 | 106.0 | 100.0 | 437 | 731 | 846 | 997 | 437 |
| 2 | c100 | 1572 | 104.8 | 100.0 | 866 | 2036 | 2286 | 2301 | 866 |
| 3 | c200 | 1554 | 103.6 | 100.0 | 1585 | 4039 | 4375 | 4494 | 1585 |
| 4 | c400 | 1542 | 102.8 | 100.0 | 3760 | 5161 | 5489 | 5489 | 3760 |
| 5 | c800 | 4623 | 102.7 | 100.0 | 7717 | 8618 | 9011 | 9994 | 7717 |
| 6 | c1200 | 4560 | 101.3 | 100.0 | 11633 | 12419 | 13533 | 15344 | 11633 |
| 7 | c1600 | 4567 | 101.5 | 100.0 | 15237 | 16843 | 18285 | 19071 | 15237 |

