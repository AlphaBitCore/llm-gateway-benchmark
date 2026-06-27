# Benchmark report — `tensorzero-550-stream`

- profile: `stream-550`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
- gateways: `tensorzero`
- mock upstream: shared (id `chatcmpl-mock`); all gateways forward to it over the private subnet
- **comparison metric: per-gateway TTFT** — the shared mock's upstream latency
  is common to every gateway, so it cancels in the gateway-to-gateway TTFT delta.

## Generator health (data validity gate)

If any row is INVALID the load generator (not the gateway) was the bottleneck —
those numbers don't count; raise `ulimit -n` on the loadtest box and re-run.

| gateway | verdict |
|---------|---------|
| tensorzero | OK (fd_limit=1048576) |

## Headline (peak stage)

| gateway | rps | ok% | lat_p99 ms | ttft_p95 ms |
|---------|----:|----:|-----------:|------------:|
| tensorzero | 1727.6 | 100.0 | 2187 | 6 |

## tensorzero

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 14612 | 974.1 | 100.0 | 50 | 60 | 80 | 100 | 2 |
| 2 | c100 | 26143 | 1742.9 | 100.0 | 60 | 70 | 80 | 90 | 3 |
| 3 | c200 | 34470 | 2298.0 | 100.0 | 80 | 130 | 160 | 181 | 5 |
| 4 | c400 | 31449 | 2096.6 | 100.0 | 170 | 374 | 497 | 641 | 5 |
| 5 | c800 | 84745 | 1883.2 | 100.0 | 347 | 1014 | 1413 | 1888 | 5 |
| 6 | c1200 | 82428 | 1831.7 | 100.0 | 535 | 1511 | 1880 | 2138 | 5 |
| 7 | c1600 | 77744 | 1727.6 | 100.0 | 825 | 1954 | 2187 | 2417 | 6 |

