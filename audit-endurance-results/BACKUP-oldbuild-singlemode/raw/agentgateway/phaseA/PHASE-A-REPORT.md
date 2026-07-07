# Phase A — governed ceiling: agentgateway

Open-loop arrival-rate steps, 300s each, profile `nonstream-550`, 2 rounds. Persistence ON.
A step PASSES only if all three hold: RSS slope ≈ 0 over the final 180s (|slope| < 50 MB/min),
p99 < 2000ms, and persisted/completed ≥ 0.999. No early abort: an OOM (mem ≥ 97% /
box unreachable) is recorded as verdict OOM with its time-to-OOM, the box auto-recovered (EC2 stop/start), and the run continues.

| round | rate req/s | verdict | fail mode | achieved rps | ok% | p99 ms | RSS base→end MB | slope MB/min | persisted/completed | host mem peak |
|---|--:|---|---|--:|--:|--:|--:|--:|--:|--:|
| v1 | 2000 | PASS | - | 2000 | 100.0 | 1 | 22→44 | 2.52 | 600000/600000 (1.0000) | 2% |
| v1 | 4000 | FAIL | latency-runaway | 4000 | 100.0 | 0 | 22→45 | 0.24 | 1200000/1200000 (1.0000) | 2% |
| v1 | 8000 | FAIL | memory-growth | 8000 | 100.0 | 0 | 21→184 | 93.27 | 2400000/2400000 (1.0000) | 2% |
| v1 | 16000 | PASS | - | 16000 | 100.0 | 1 | 22→82 | -17.40 | 4800000/4800000 (1.0000) | 3% |
| v1 | 24000 | FAIL | memory-growth | 23999 | 100.0 | 1585 | 22→9633 | 1188.17 | 7199972/7199972 (1.0000) | 31% |
| v2 | 2000 | PASS | - | 1999 | 100.0 | 1 | 22→37 | 0.09 | 599998/599998 (1.0000) | 2% |
| v2 | 4000 | FAIL | latency-runaway | 4000 | 100.0 | 0 | 22→41 | 0.29 | 1200000/1200000 (1.0000) | 2% |
| v2 | 8000 | FAIL | latency-runaway | 8000 | 100.0 | 0 | 22→62 | 1.63 | 2400000/2400000 (1.0000) | 2% |
| v2 | 16000 | PASS | - | 16000 | 100.0 | 2 | 22→95 | -37.63 | 4800000/4800000 (1.0000) | 5% |
| v2 | 24000 | FAIL | memory-growth | 24000 | 100.0 | 2514 | 25→9533 | 1236.24 | 7200000/7200000 (1.0000) | 31% |

**Governed ceiling: 16000 req/s** — the highest open-loop rate that stayed bounded, sane, and complete.

**First failing step (per round):**
- v1: @4000 req/s → latency-runaway
- v2: @4000 req/s → latency-runaway

**Crash points (OOM — recorded honestly, box auto-recovered):**
