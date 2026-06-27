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
| litellm | 188.3 | 100.0 | 9601 | 8552 |

## litellm

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 2940 | 196.0 | 100.0 | 234 | 480 | 633 | 739 | 234 |
| 2 | c100 | 2902 | 193.5 | 100.0 | 466 | 965 | 1143 | 1225 | 466 |
| 3 | c200 | 2880 | 192.0 | 100.0 | 961 | 1749 | 1995 | 2011 | 961 |
| 4 | c400 | 2829 | 188.6 | 100.0 | 2093 | 2826 | 2990 | 3004 | 2093 |
| 5 | c800 | 8435 | 187.4 | 100.0 | 4276 | 4669 | 4768 | 5063 | 4276 |
| 6 | c1200 | 8452 | 187.8 | 100.0 | 6406 | 6767 | 6996 | 7351 | 6406 |
| 7 | c1600 | 8474 | 188.3 | 100.0 | 8552 | 9339 | 9601 | 10125 | 8552 |

