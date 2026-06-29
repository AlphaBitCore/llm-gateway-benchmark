# Benchmark report — `litellm-128-stream`

- profile: `stream-128`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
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
| litellm | 158.4 | 100.0 | 12157 | 9994 |

## litellm

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 2648 | 176.5 | 100.0 | 182 | 1298 | 1700 | 1855 | 181 |
| 2 | c100 | 2562 | 170.8 | 100.0 | 452 | 1970 | 2531 | 2625 | 450 |
| 3 | c200 | 2461 | 164.1 | 100.0 | 1192 | 2531 | 3039 | 3477 | 1192 |
| 4 | c400 | 2506 | 167.1 | 100.0 | 2269 | 3645 | 4055 | 4104 | 2269 |
| 5 | c800 | 7301 | 162.2 | 100.0 | 4866 | 5587 | 5980 | 6362 | 4866 |
| 6 | c1200 | 7215 | 160.3 | 100.0 | 7487 | 8208 | 8552 | 9142 | 7487 |
| 7 | c1600 | 7126 | 158.4 | 100.0 | 9994 | 11370 | 12157 | 12878 | 9994 |

