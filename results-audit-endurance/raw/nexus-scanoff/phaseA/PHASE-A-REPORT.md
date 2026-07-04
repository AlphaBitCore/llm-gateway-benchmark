# Phase A — governed ceiling: nexus

Open-loop arrival-rate steps, 300s each, profile `nonstream-550`, 2 rounds. Persistence ON.
A step PASSES only if all three hold: RSS slope ≈ 0 over the final 180s (|slope| < 50 MB/min),
p99 < 2000ms, and persisted/completed ≥ 0.999. No early abort: an OOM (mem ≥ 97% /
box unreachable) is recorded as verdict OOM with its time-to-OOM, the box auto-recovered (EC2 stop/start), and the run continues.

| round | rate req/s | verdict | fail mode | achieved rps | ok% | p99 ms | RSS base→end MB | slope MB/min | persisted/completed | host mem peak |
|---|--:|---|---|--:|--:|--:|--:|--:|--:|--:|
| v1 | 2000 | PASS | - | 2000 | 100.0 | 1 | 606→559 | -18.70 | 600002/600000 (1.0000) | 6% |
| v1 | 4000 | PASS | - | 4000 | 100.0 | 1 | 385→759 | 6.68 | 1200000/1200000 (1.0000) | 6% |
| v1 | 8000 | PASS | - | 8000 | 100.0 | 6 | 292→605 | 14.25 | 2399992/2400000 (1.0000) | 8% |
| v1 | 16000 | PASS | - | 16000 | 100.0 | 41 | 1019→1395 | -13.05 | 4800000/4800000 (1.0000) | 11% |
| v1 | 24000 | PASS | - | 23999 | 100.0 | 92 | 969→1913 | -21.29 | 7199999/7199999 (1.0000) | 19% |
| v2 | 2000 | PASS | - | 2000 | 100.0 | 4 | 1238→1426 | -54.90 | 600000/600000 (1.0000) | 9% |
| v2 | 4000 | PASS | - | 4000 | 100.0 | 5 | 1234→1514 | -11.20 | 1200000/1200000 (1.0000) | 9% |
| v2 | 8000 | PASS | - | 8000 | 100.0 | 10 | 923→1485 | 1.34 | 2400000/2400000 (1.0000) | 11% |
| v2 | 16000 | PASS | - | 16000 | 100.0 | 35 | 1206→1662 | -19.87 | 4800000/4800000 (1.0000) | 13% |
| v2 | 24000 | FAIL | latency-runaway | 24000 | 100.0 | 4767 | 1089→1930 | -31.58 | 7200000/7200000 (1.0000) | 27% |

**Governed ceiling: 24000 req/s** — the highest open-loop rate that stayed bounded, sane, and complete.

**First failing step (per round):**
- v2: @24000 req/s → latency-runaway

**Crash points (OOM — recorded honestly, box auto-recovered):**
