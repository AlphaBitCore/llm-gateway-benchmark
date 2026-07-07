# Phase A — governed ceiling: bifrost

Open-loop arrival-rate steps, 300s each, profile `nonstream-550`, 2 rounds. Persistence ON.
A step PASSES only if all three hold: RSS slope ≈ 0 over the final 180s (|slope| < 50 MB/min),
p99 < 2000ms, and persisted/completed ≥ 0.999. No early abort: an OOM (mem ≥ 97% /
box unreachable) is recorded as verdict OOM with its time-to-OOM, the box auto-recovered (EC2 stop/start), and the run continues.

| round | rate req/s | verdict | fail mode | achieved rps | ok% | p99 ms | RSS base→end MB | slope MB/min | persisted/completed | host mem peak | gen cpu peak |
|---|--:|---|---|--:|--:|--:|--:|--:|--:|--:|--:|
| v1 | 2000 | FAIL | record-loss | 2000 | 100.0 | 2 | 308→885 | 30.06 | 271001/600000 (0.4517) | 4% | 100% |
| v1 | 4000 | FAIL | memory-growth | 3999 | 100.0 | 3 | 314→1083 | 65.83 | 265000/1199999 (0.2208) | 5% | 100% |
| v1 | 8000 | FAIL | memory-growth | 8000 | 100.0 | 3 | 316→1461 | 146.73 | 260000/2400000 (0.1083) | 6% | 17% |
| v1 | 16000 | FAIL | memory-growth | 16000 | 100.0 | 14 | 317→3012 | 548.28 | 224000/4800000 (0.0467) | 11% | 28% |
| v1 | 24000 | FAIL | latency-runaway | 24000 | 100.0 | 7454 | 319→8821 | -833.34 | 80000/7200000 (0.0111) | 52% | 100% |
| v2 | 2000 | FAIL | record-loss | 2000 | 100.0 | 2 | 305→887 | 35.55 | 266000/600000 (0.4433) | 4% | 100% |
| v2 | 4000 | FAIL | memory-growth | 4000 | 100.0 | 3 | 317→1064 | 69.99 | 266000/1200000 (0.2217) | 5% | 100% |
| v2 | 8000 | FAIL | memory-growth | 8000 | 100.0 | 3 | 314→1471 | 141.05 | 260000/2400000 (0.1083) | 6% | 100% |
| v2 | 16000 | FAIL | memory-growth | 16000 | 100.0 | 15 | 317→3062 | 769.24 | 222000/4800000 (0.0462) | 11% | 27% |
| v2 | 24000 | FAIL | latency-runaway | 24000 | 100.0 | 6733 | 309→6802 | -1524.24 | 76000/7200000 (0.0106) | 49% | 100% |
> ⚠ gen-cpu co-limit: vv1 @2000 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv1 @4000 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv1 @24000 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv2 @2000 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv2 @4000 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv2 @8000 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv2 @24000 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).

**No step passed** — even the lowest rate failed a criterion (see the fail-mode column).

**First failing step (per round):**
- v1: @2000 req/s → record-loss
- v2: @2000 req/s → record-loss

**Crash points (OOM — recorded honestly, box auto-recovered):**
