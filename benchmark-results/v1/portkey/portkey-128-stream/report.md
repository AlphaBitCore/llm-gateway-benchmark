# Benchmark report — `portkey-128-stream`

- profile: `stream-128`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
- gateways: `portkey`
- mock upstream: shared (id `chatcmpl-mock`); all gateways forward to it over the private subnet
- **comparison metric: per-gateway TTFT** — the shared mock's upstream latency
  is common to every gateway, so it cancels in the gateway-to-gateway TTFT delta.

## Generator health (data validity gate)

If any row is INVALID the load generator (not the gateway) was the bottleneck —
those numbers don't count; raise `ulimit -n` on the loadtest box and re-run.

| gateway | verdict |
|---------|---------|
| portkey | OK (fd_limit=1048576) |

## Headline (peak stage)

| gateway | rps | ok% | lat_p99 ms | ttft_p95 ms |
|---------|----:|----:|-----------:|------------:|
| portkey | 4308.9 | 100.0 | 427 | 388 |

## portkey

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 25511 | 1700.7 | 100.0 | 29 | 31 | 34 | 44 | 29 |
| 2 | c100 | 48725 | 3248.3 | 100.0 | 30 | 36 | 41 | 52 | 30 |
| 3 | c200 | 64469 | 4297.9 | 100.0 | 45 | 61 | 72 | 115 | 45 |
| 4 | c400 | 64440 | 4296.0 | 100.0 | 95 | 111 | 124 | 176 | 94 |
| 5 | c800 | 192856 | 4285.7 | 100.0 | 194 | 212 | 225 | 267 | 193 |
| 6 | c1200 | 193201 | 4293.4 | 100.0 | 292 | 314 | 327 | 364 | 292 |
| 7 | c1600 | 193900 | 4308.9 | 100.0 | 388 | 413 | 427 | 468 | 388 |

