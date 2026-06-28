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
| litellm | 185.4 | 100.0 | 9732 | 8684 |

## litellm

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 2921 | 194.7 | 100.0 | 236 | 641 | 662 | 903 | 236 |
| 2 | c100 | 2899 | 193.3 | 100.0 | 472 | 1200 | 1454 | 1470 | 472 |
| 3 | c200 | 2859 | 190.6 | 100.0 | 985 | 1749 | 2019 | 2036 | 985 |
| 4 | c400 | 2811 | 187.4 | 100.0 | 2105 | 2744 | 2990 | 3022 | 2105 |
| 5 | c800 | 8385 | 186.3 | 100.0 | 4276 | 4604 | 4801 | 4833 | 4276 |
| 6 | c1200 | 8399 | 186.6 | 100.0 | 6472 | 6832 | 6996 | 7256 | 6472 |
| 7 | c1600 | 8345 | 185.4 | 100.0 | 8684 | 9404 | 9732 | 9994 | 8684 |

