# Phase A — governed ceiling: nexus

Open-loop arrival-rate steps, 300s each, profile `nonstream-550`, 2 rounds. Persistence ON.
A step PASSES only if all three hold: RSS slope ≈ 0 over the final 180s (|slope| < 50 MB/min),
p99 < 2000ms, and persisted/completed ≥ 0.999. No early abort: an OOM (mem ≥ 97% /
box unreachable) is recorded as verdict OOM with its time-to-OOM, the box auto-recovered (EC2 stop/start), and the run continues.

| round | rate req/s | verdict | fail mode | achieved rps | ok% | p99 ms | RSS base→end MB | slope MB/min | persisted/completed | host mem peak |
|---|--:|---|---|--:|--:|--:|--:|--:|--:|--:|
| v1 | 2000 | PASS | - | 2000 | 100.0 | 1 | 1273→595 | 9.79 | 600002/600000 (1.0000) | 8% |
| v1 | 4000 | PASS | - | 4000 | 100.0 | 2 | 684→703 | 6.65 | 1200000/1200000 (1.0000) | 9% |
| v1 | 8000 | PASS | - | 8000 | 100.0 | 18 | 938→1169 | -29.03 | 2400000/2400000 (1.0000) | 25% |
| v1 | 16000 | FAIL | latency-runaway | 13123 | 98.7 | 119799 | 1092→22102 | 12.58 | 3979736/3980083 (0.9999) | 78% |
| v1 | 24000 | OOM | OOM@119s | 4499 | 100.0 | 7290 | 754→26277 | 11487.31 | 1642200/1642244 (1.0000) | 97% |
| v2 | 2000 | PASS | - | 2000 | 100.0 | 1 | 1191→673 | -4.58 | 600000/600000 (1.0000) | 7% |
| v2 | 4000 | PASS | - | 4000 | 100.0 | 2 | 528→696 | 5.60 | 1200000/1200000 (1.0000) | 8% |
| v2 | 8000 | PASS | - | 8000 | 100.0 | 9 | 849→1045 | -16.68 | 2400000/2400000 (1.0000) | 10% |
| v2 | 16000 | FAIL | latency-runaway | 14555 | 98.8 | 105644 | 856→22151 | 19.81 | 4388185/4388351 (1.0000) | 77% |
| v2 | 24000 | FAIL | latency-runaway | 0 |  | 0 | 868→868 | 0 | 80/0 () | 6% |

**Governed ceiling: 8000 req/s** — the highest open-loop rate that stayed bounded, sane, and complete.

**First failing step (per round):**
- v1: @16000 req/s → latency-runaway
- v2: @16000 req/s → latency-runaway

**Crash points (OOM — recorded honestly, box auto-recovered):**
- v1 @24000 req/s → OOM@119s (persisted 1642200 of 1642244 before dying)
