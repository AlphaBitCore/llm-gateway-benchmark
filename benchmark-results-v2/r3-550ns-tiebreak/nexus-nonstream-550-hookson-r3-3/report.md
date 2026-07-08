# Benchmark report — `nexus-nonstream-550-hookson-r3-3`

- profile: `nonstream-550`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `on`
- gateways: `nexus`
- mock upstream: shared (id `chatcmpl-mock`); all gateways forward to it over the private subnet
- **comparison metric: per-gateway TTFT** — the shared mock's upstream latency
  is common to every gateway, so it cancels in the gateway-to-gateway TTFT delta.

## Generator health (data validity gate)

If any row is INVALID the load generator (not the gateway) was the bottleneck —
those numbers don't count; raise `ulimit -n` on the loadtest box and re-run.

| gateway | verdict |
|---------|---------|
| nexus | OK (fd_limit=1048576) |

## Headline (peak stage)

| gateway | rps | ok% | lat_p99 ms | ttft_p95 ms |
|---------|----:|----:|-----------:|------------:|
| nexus | 22819.2 | 100.0 | 233 | 61 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 446652 | 29776.8 | 100.0 | 1 | 3 | 8 | 17 | 1 |
| 2 | c100 | 422573 | 28171.5 | 100.0 | 3 | 10 | 18 | 31 | 3 |
| 3 | c200 | 412353 | 27490.2 | 100.0 | 5 | 21 | 35 | 63 | 5 |
| 4 | c400 | 410027 | 27335.1 | 100.0 | 10 | 42 | 85 | 145 | 10 |
| 5 | c800 | 1173752 | 26083.4 | 100.0 | 25 | 73 | 112 | 182 | 25 |
| 6 | c1200 | 1148809 | 25529.1 | 100.0 | 40 | 105 | 159 | 282 | 40 |
| 7 | c1600 | 1026864 | 22819.2 | 100.0 | 61 | 149 | 233 | 388 | 61 |

