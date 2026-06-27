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
| litellm | 102.4 | 100.0 | 16679 | 14385 |

## litellm

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 1606 | 107.1 | 100.0 | 290 | 1995 | 2269 | 2269 | 290 |
| 2 | c100 | 1593 | 106.2 | 100.0 | 707 | 3170 | 3695 | 3711 | 707 |
| 3 | c200 | 1583 | 105.5 | 100.0 | 1397 | 4735 | 5816 | 6334 | 1397 |
| 4 | c400 | 1564 | 104.3 | 100.0 | 3695 | 6177 | 7782 | 8143 | 3695 |
| 5 | c800 | 4692 | 104.3 | 100.0 | 7619 | 9470 | 10125 | 10781 | 7619 |
| 6 | c1200 | 4670 | 103.8 | 100.0 | 11502 | 12222 | 12943 | 14516 | 11502 |
| 7 | c1600 | 4606 | 102.4 | 100.0 | 14385 | 16024 | 16679 | 18022 | 14385 |

