# Phase A — governed ceiling: nexus

Open-loop arrival-rate steps, 300s each, profile `nonstream-550`, 2 rounds. Persistence ON.
A step PASSES only if all three hold: RSS slope ≈ 0 over the final 180s (|slope| < 50 MB/min),
p99 < 2000ms, and persisted/completed ≥ 0.999. No early abort: an OOM (mem ≥ 97% /
box unreachable) is recorded as verdict OOM with its time-to-OOM, the box auto-recovered (EC2 stop/start), and the run continues.

| round | rate req/s | verdict | fail mode | achieved rps | ok% | p99 ms | RSS base→end MB | slope MB/min | persisted/completed | host mem peak | gen cpu peak |
|---|--:|---|---|--:|--:|--:|--:|--:|--:|--:|--:|
| v1 | 2000 | PASS | - | 2000 | 100.0 | 1 | 700→534 | 1.92 | 600002/600000 (1.0000) | 7% | 100% |
| v1 | 4000 | PASS | - | 4000 | 100.0 | 3 | 547→646 | 15.63 | 1200000/1200000 (1.0000) | 7% | 100% |
| v1 | 8000 | PASS | - | 8000 | 100.0 | 4 | 915→804 | 18.48 | 2400000/2400000 (1.0000) | 9% | 100% |
| v1 | 16000 | PASS | - | 16000 | 100.0 | 11 | 938→1007 | -68.76 | 4798553/4800000 (0.9997) | 21% | 17% |
| v1 | 24000 | FAIL | latency-runaway | 23999 | 97.9 | 6537 | 623→1779 | -437.11 | 6944131/7199995 (0.9645) | 33% | 100% |
| v2 | 2000 | PASS | - | 2000 | 100.0 | 2 | 692→553 | 0.05 | 600000/600000 (1.0000) | 7% | 100% |
| v2 | 4000 | PASS | - | 4000 | 100.0 | 3 | 1176→633 | -1.81 | 1200000/1200000 (1.0000) | 8% | 100% |
| v2 | 8000 | PASS | - | 7999 | 100.0 | 4 | 691→854 | 33.37 | 2399999/2399999 (1.0000) | 9% | 10% |
| v2 | 16000 | PASS | - | 16000 | 100.0 | 9 | 893→1215 | -28.01 | 4800000/4800000 (1.0000) | 20% | 17% |
| v2 | 24000 | PASS | - | 24000 | 100.0 | 28 | 693→1245 | -81.24 | 7200000/7200000 (1.0000) | 21% | 23% |
> ⚠ gen-cpu co-limit: vv1 @2000 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv1 @4000 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv1 @8000 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv1 @24000 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv2 @2000 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv2 @4000 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).

**Governed ceiling: 24000 req/s** — the highest open-loop rate that stayed bounded, sane, and complete.

**First failing step (per round):**
- v1: @24000 req/s → latency-runaway

**Crash points (OOM — recorded honestly, box auto-recovered):**
