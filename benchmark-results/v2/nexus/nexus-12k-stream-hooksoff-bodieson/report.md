# Benchmark report — `nexus-12k-stream-hooksoff-bodieson`

- profile: `stream`  ·  stages: `50:30s,100:30s,200:60s,400:60s,800:60s`  ·  nexus hooks: `off`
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
| nexus | 8609.4 | 100.0 | 260 | 83 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 180708 | 9035.4 | 100.0 | 5 | 11 | 16 | 27 | 4 |
| 2 | c100 | 156434 | 7821.7 | 100.0 | 9 | 35 | 57 | 84 | 8 |
| 3 | c200 | 334431 | 6688.6 | 100.0 | 21 | 83 | 122 | 181 | 21 |
| 4 | c400 | 364849 | 7297.0 | 100.0 | 44 | 139 | 195 | 278 | 43 |
| 5 | c800 | 430469 | 8609.4 | 100.0 | 84 | 188 | 260 | 394 | 83 |

