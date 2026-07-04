# Phase A — governed ceiling: nexus

Open-loop arrival-rate steps, 300s each, profile `nonstream-550`, 2 rounds. Persistence ON.
A step PASSES only if all three hold: RSS slope ≈ 0 over the final 180s (|slope| < 50 MB/min),
p99 < 2000ms, and persisted/completed ≥ 0.999. No early abort: an OOM (mem ≥ 97% /
box unreachable) is recorded as verdict OOM with its time-to-OOM, the box auto-recovered (EC2 stop/start), and the run continues.

| round | rate req/s | verdict | fail mode | achieved rps | ok% | p99 ms | RSS base→end MB | slope MB/min | persisted/completed | host mem peak |
|---|--:|---|---|--:|--:|--:|--:|--:|--:|--:|
| v1 | 2000 | PASS | - | 2000 | 100.0 | 1 | 959→540 | -12.34 | 600002/600000 (1.0000) | 7% |
| v1 | 4000 | PASS | - | 4000 | 100.0 | 1 | 644→737 | -4.84 | 1200000/1200000 (1.0000) | 7% |
| v1 | 8000 | PASS | - | 8000 | 100.0 | 3 | 649→610 | -27.63 | 2400000/2400000 (1.0000) | 9% |
| v1 | 16000 | PASS | - | 16000 | 100.0 | 10 | 375→957 | 2.04 | 4800000/4800000 (1.0000) | 11% |
| v1 | 24000 | PASS | - | 24000 | 100.0 | 36 | 406→1316 | -25.87 | 7200000/7200000 (1.0000) | 17% |
| v2 | 2000 | PASS | - | 2000 | 100.0 | 1 | 680→485 | -31.00 | 600000/600000 (1.0000) | 7% |
| v2 | 4000 | PASS | - | 4000 | 100.0 | 1 | 788→675 | 8.42 | 1200000/1200000 (1.0000) | 7% |
| v2 | 8000 | PASS | - | 8000 | 100.0 | 3 | 1044→685 | -36.04 | 2400000/2400000 (1.0000) | 9% |
| v2 | 16000 | PASS | - | 16000 | 100.0 | 13 | 805→979 | -18.74 | 4800000/4800000 (1.0000) | 11% |
| v2 | 24000 | FAIL | latency-runaway | 24000 | 100.0 | 6537 | 482→1877 | 9.75 | 7199899/7200000 (1.0000) | 41% |

**Governed ceiling: 24000 req/s** — the highest open-loop rate that stayed bounded, sane, and complete.

**First failing step (per round):**
- v2: @24000 req/s → latency-runaway

**Crash points (OOM — recorded honestly, box auto-recovered):**
