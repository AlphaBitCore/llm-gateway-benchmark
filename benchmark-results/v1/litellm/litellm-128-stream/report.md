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
| litellm | 160.7 | 100.0 | 11567 | 9863 |

## litellm

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 2676 | 178.4 | 100.0 | 251 | 600 | 731 | 977 | 251 |
| 2 | c100 | 2431 | 162.1 | 100.0 | 515 | 1323 | 1896 | 1961 | 515 |
| 3 | c200 | 2347 | 156.5 | 100.0 | 1225 | 2269 | 2843 | 2941 | 1225 |
| 4 | c400 | 2389 | 159.3 | 100.0 | 2482 | 3400 | 3809 | 4006 | 2482 |
| 5 | c800 | 7348 | 163.3 | 100.0 | 4866 | 5587 | 6013 | 6373 | 4866 |
| 6 | c1200 | 7191 | 159.8 | 100.0 | 7553 | 8487 | 8749 | 9273 | 7553 |
| 7 | c1600 | 7232 | 160.7 | 100.0 | 9863 | 11174 | 11567 | 12091 | 9863 |

