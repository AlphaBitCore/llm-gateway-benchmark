# Benchmark report — `portkey-128-nonstream`

- profile: `nonstream-128`  ·  stages: `50:30s,100:30s,200:30s,400:30s,800:60s,1200:60s,1600:60s`  ·  nexus hooks: `off`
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
| portkey | 9606.0 | 100.0 | 252 | 162 |

## portkey

| stage | conc | reqs | rps | ok% | lat_p50 | lat_p95 | lat_p99 | ttft_p50 | ttft_p95 |
|------:|-----:|-----:|----:|----:|--------:|--------:|--------:|---------:|---------:|
| 1 | c50 | 143403 | 9560.2 | 100.0 | 4 | 15 | 21 | 69 | 4 |
| 2 | c100 | 149250 | 9950.0 | 100.0 | 9 | 21 | 33 | 81 | 9 |
| 3 | c200 | 149071 | 9938.1 | 100.0 | 17 | 33 | 61 | 99 | 17 |
| 4 | c400 | 148852 | 9923.5 | 100.0 | 36 | 61 | 106 | 128 | 36 |
| 5 | c800 | 432328 | 9607.3 | 100.0 | 81 | 118 | 159 | 182 | 81 |
| 6 | c1200 | 435470 | 9677.1 | 100.0 | 118 | 175 | 206 | 232 | 118 |
| 7 | c1600 | 432269 | 9606.0 | 100.0 | 162 | 222 | 252 | 284 | 162 |

