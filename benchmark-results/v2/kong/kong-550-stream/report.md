# Benchmark report — `kong-550-stream`

- profile: `stream-550`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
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
| kong | 6350.7 | 100.0 | 891 | 185 |

## kong

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 66551 | 4436.7 | 100.0 | 5 | 54 | 104 | 148 | 3 |
| 2 | c100 | 76070 | 5071.3 | 100.0 | 7 | 95 | 144 | 176 | 5 |
| 3 | c200 | 84739 | 5649.3 | 100.0 | 16 | 128 | 172 | 208 | 14 |
| 4 | c400 | 90329 | 6021.9 | 100.0 | 48 | 189 | 254 | 312 | 46 |
| 5 | c800 | 278813 | 6195.8 | 100.0 | 100 | 361 | 476 | 575 | 98 |
| 6 | c1200 | 282067 | 6268.2 | 100.0 | 132 | 641 | 829 | 985 | 129 |
| 7 | c1600 | 285782 | 6350.7 | 100.0 | 187 | 715 | 891 | 1006 | 185 |

