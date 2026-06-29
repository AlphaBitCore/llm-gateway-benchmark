# Benchmark report — `portkey-12k-nonstream`

- profile: `nonstream`  ·  stages: `50:30s,100:30s,200:60s,400:60s,800:60s`  ·  nexus hooks: `off`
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
| portkey | 4774.9 | 100.0 | 244 | 161 |

## portkey

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 77566 | 3878.3 | 100.0 | 10 | 32 | 52 | 87 | 10 |
| 2 | c100 | 99126 | 4956.3 | 100.0 | 19 | 33 | 64 | 97 | 19 |
| 3 | c200 | 251537 | 5030.7 | 100.0 | 36 | 60 | 91 | 122 | 36 |
| 4 | c400 | 250426 | 5008.5 | 100.0 | 77 | 116 | 147 | 173 | 77 |
| 5 | c800 | 238747 | 4774.9 | 100.0 | 161 | 219 | 244 | 275 | 161 |

