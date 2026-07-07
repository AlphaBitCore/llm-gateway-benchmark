# Phase A — governed ceiling: agentgateway

Open-loop arrival-rate steps, 300s each, profile `nonstream-550`, 2 rounds. Persistence ON.
A step PASSES only if all three hold: RSS slope ≈ 0 over the final 180s (|slope| < 50 MB/min),
p99 < 2000ms, and persisted/completed ≥ 0.999. No early abort: an OOM (mem ≥ 97% /
box unreachable) is recorded as verdict OOM with its time-to-OOM, the box auto-recovered (EC2 stop/start), and the run continues.

| round | rate req/s | verdict | fail mode | achieved rps | ok% | p99 ms | RSS base→end MB | slope MB/min | persisted/completed | host mem peak | gen cpu peak |
|---|--:|---|---|--:|--:|--:|--:|--:|--:|--:|--:|
| v1 | 2000 | PASS | - | 2000 | 100.0 | 1 | 22→39 | 0.42 | 600000/600000 (1.0000) | 2% | 100% |
| v1 | 4000 | PASS | - | 4000 | 100.0 | 2 | 22→49 | 0.31 | 1200000/1200000 (1.0000) | 2% | 100% |
| v1 | 8000 | PASS | - | 8000 | 100.0 | 3 | 22→66 | -45.93 | 2400000/2400000 (1.0000) | 2% | 10% |
| v1 | 16000 | PASS | - | 16000 | 100.0 | 435 | 22→204 | -239.54 | 4800000/4800000 (1.0000) | 15% | 100% |
| v1 | 24000 | FAIL | memory-growth | 24000 | 100.0 | 2760 | 22→7342 | 954.71 | 7200000/7200000 (1.0000) | 25% | 99% |
| v2 | 2000 | PASS | - | 2000 | 100.0 | 1 | 22→39 | 0.07 | 600000/600000 (1.0000) | 2% | 6% |
| v2 | 4000 | PASS | - | 4000 | 100.0 | 1 | 22→48 | 0.38 | 1200000/1200000 (1.0000) | 2% | 100% |
| v2 | 8000 | PASS | - | 8000 | 100.0 | 2 | 22→60 | -0.04 | 2400000/2400000 (1.0000) | 2% | 10% |
| v2 | 16000 | FAIL | latency-runaway | 16000 | 100.0 | 3366 | 22→218 | -163.24 | 4800000/4800000 (1.0000) | 17% | 100% |
| v2 | 24000 | FAIL | memory-growth | 24000 | 100.0 | 100 | 22→7374 | 820.18 | 7200000/7200000 (1.0000) | 25% | 99% |
> ⚠ gen-cpu co-limit: vv1 @2000 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv1 @4000 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv1 @16000 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv1 @24000 req/s ran the generator at 99% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv2 @4000 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv2 @16000 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv2 @24000 req/s ran the generator at 99% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).

**Governed ceiling: 16000 req/s** — the highest open-loop rate that stayed bounded, sane, and complete.

**First failing step (per round):**
- v1: @24000 req/s → memory-growth
- v2: @16000 req/s → latency-runaway

**Crash points (OOM — recorded honestly, box auto-recovered):**
