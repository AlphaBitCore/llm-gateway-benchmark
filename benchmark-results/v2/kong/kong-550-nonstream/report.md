# Benchmark report — `kong-550-nonstream`

- profile: `nonstream-550`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
- gateways: `kong`
- mock upstream: shared (id `chatcmpl-mock`); all gateways forward to it over the private subnet
- **comparison metric: per-gateway TTFT** — the shared mock's upstream latency
  is common to every gateway, so it cancels in the gateway-to-gateway TTFT delta.

## Generator health (data validity gate)

If any row is INVALID the load generator (not the gateway) was the bottleneck —
those numbers don't count; raise `ulimit -n` on the loadtest box and re-run.

| gateway | verdict |
|---------|---------|
| kong | OK (fd_limit=1048576) |

## Headline (peak stage)

| gateway | rps | ok% | lat_p99 ms | ttft_p95 ms |
|---------|----:|----:|-----------:|------------:|
| kong | 19443.1 | 100.0 | 178 | 73 |

## kong

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 213424 | 14228.3 | 100.0 | 3 | 5 | 19 | 32 | 3 |
| 2 | c100 | 243442 | 16229.5 | 100.0 | 5 | 11 | 35 | 61 | 5 |
| 3 | c200 | 264217 | 17614.5 | 100.0 | 10 | 19 | 63 | 81 | 10 |
| 4 | c400 | 278755 | 18583.7 | 100.0 | 20 | 38 | 90 | 101 | 20 |
| 5 | c800 | 859491 | 19099.8 | 100.0 | 38 | 101 | 122 | 133 | 37 |
| 6 | c1200 | 862478 | 19166.2 | 100.0 | 54 | 130 | 149 | 159 | 54 |
| 7 | c1600 | 874941 | 19443.1 | 100.0 | 73 | 159 | 178 | 193 | 73 |

