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
| nexus | 10434.0 | 100.0 | 323 | 63 |

## nexus

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 196902 | 9845.1 | 100.0 | 4 | 10 | 15 | 26 | 4 |
| 2 | c100 | 207368 | 10368.4 | 100.0 | 8 | 23 | 34 | 54 | 7 |
| 3 | c200 | 534160 | 10683.2 | 100.0 | 14 | 48 | 71 | 110 | 14 |
| 4 | c400 | 518679 | 10373.6 | 100.0 | 29 | 102 | 174 | 273 | 28 |
| 5 | c800 | 521700 | 10434.0 | 100.0 | 63 | 189 | 323 | 515 | 63 |

