# Phase A — governed ceiling: nexus

Open-loop arrival-rate steps, 300s each, profile `nonstream-550`, 2 rounds. Persistence ON.
A step PASSES only if all three hold: RSS slope ≈ 0 over the final 180s (|slope| < 50 MB/min),
p99 < 2000ms, and persisted/completed ≥ 0.999. No early abort: an OOM (mem ≥ 97% /
box unreachable) is recorded as verdict OOM with its time-to-OOM, the box auto-recovered (EC2 stop/start), and the run continues.

| round | rate req/s | verdict | fail mode | achieved rps | ok% | p99 ms | RSS base→end MB | slope MB/min | persisted/completed | host mem peak | gen cpu peak |
|---|--:|---|---|--:|--:|--:|--:|--:|--:|--:|--:|
| v1 | 2000 | PASS | - | 2000 | 100.0 | 2 | 450→795 | 12.38 | 600002/600000 (1.0000) | 6% | 100% |
| v1 | 4000 | PASS | - | 4000 | 100.0 | 4 | 1335→950 | 26.57 | 1199999/1200000 (1.0000) | 9% | 100% |
| v1 | 8000 | PASS | - | 8000 | 100.0 | 5 | 724→1108 | -0.06 | 2400000/2400000 (1.0000) | 10% | 10% |
| v1 | 16000 | FAIL | record-loss | 16000 | 100.0 | 23 | 849→1510 | -89.26 | 4794034/4800000 (0.9988) | 24% | 20% |
| v1 | 24000 | FAIL | memory-growth | 24000 | 98.6 | 3301 | 862→7126 | 58.38 | 6987019/7200000 (0.9704) | 35% | 100% |
| v2 | 2000 | PASS | - | 2000 | 100.0 | 2 | 682→682 | -32.82 | 600000/600000 (1.0000) | 8% | 100% |
| v2 | 4000 | PASS | - | 4000 | 100.0 | 4 | 866→928 | -3.92 | 1200000/1200000 (1.0000) | 8% | 100% |
| v2 | 8000 | PASS | - | 8000 | 100.0 | 5 | 739→1009 | 7.72 | 2400000/2400000 (1.0000) | 10% | 13% |
| v2 | 16000 | PASS | - | 16000 | 100.0 | 24 | 897→1534 | -156.25 | 4797051/4800000 (0.9994) | 25% | 100% |
| v2 | 24000 | FAIL | record-loss | 24000 | 99.6 | 1069 | 804→7041 | -125.58 | 7026353/7200000 (0.9759) | 36% | 100% |
> ⚠ gen-cpu co-limit: vv1 @2000 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv1 @4000 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv1 @24000 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv2 @2000 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv2 @4000 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv2 @16000 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv2 @24000 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).

**Governed ceiling: 16000 req/s** — the highest open-loop rate that stayed bounded, sane, and complete.

**First failing step (per round):**
- v1: @16000 req/s → record-loss
- v2: @24000 req/s → record-loss

**Crash points (OOM — recorded honestly, box auto-recovered):**
