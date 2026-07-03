# Phase A — governed ceiling: bifrost

Open-loop arrival-rate steps, 300s each, profile `nonstream-550`, 2 rounds. Persistence ON.
A step PASSES only if all three hold: RSS slope ≈ 0 over the final 180s (|slope| < 50 MB/min),
p99 < 2000ms, and persisted/completed ≥ 0.999. No early abort: an OOM (mem ≥ 97% /
box unreachable) is recorded as verdict OOM with its time-to-OOM, the box auto-recovered (EC2 stop/start), and the run continues.

| round | rate req/s | verdict | fail mode | achieved rps | ok% | p99 ms | RSS base→end MB | slope MB/min | persisted/completed | host mem peak |
|---|--:|---|---|--:|--:|--:|--:|--:|--:|--:|
| v1 | 2000 | FAIL | record-loss | 2000 | 100.0 | 1 | 321→861 | 20.64 | 312834/600000 (0.5214) | 4% |
| v1 | 4000 | FAIL | memory-growth | 4000 | 100.0 | 1 | 307→1068 | 110.85 | 308000/1200000 (0.2567) | 5% |
| v1 | 8000 | FAIL | memory-growth | 8000 | 100.0 | 2 | 317→1490 | 169.44 | 297000/2400000 (0.1237) | 6% |
| v1 | 16000 | FAIL | memory-growth | 16000 | 100.0 | 16 | 319→3014 | 442.23 | 252000/4800000 (0.0525) | 12% |
| v1 | 24000 | FAIL | latency-runaway | 24000 | 100.0 | 5914 | 318→7702 | -1434.47 | 75000/7200000 (0.0104) | 47% |
| v2 | 2000 | FAIL | record-loss | 2000 | 100.0 | 1 | 318→870 | 21.79 | 313296/600000 (0.5222) | 4% |
| v2 | 4000 | FAIL | memory-growth | 4000 | 100.0 | 1 | 316→1034 | 65.01 | 307214/1200000 (0.2560) | 5% |
| v2 | 8000 | FAIL | memory-growth | 8000 | 100.0 | 2 | 313→1462 | 105.05 | 295000/2400000 (0.1229) | 6% |
| v2 | 16000 | FAIL | memory-growth | 16000 | 100.0 | 17 | 313→3005 | 370.79 | 253000/4800000 (0.0527) | 11% |
| v2 | 24000 | FAIL | latency-runaway | 24000 | 100.0 | 4767 | 317→8948 | -1053.80 | 65000/7200000 (0.0090) | 47% |

**No step passed** — even the lowest rate failed a criterion (see the fail-mode column).

**First failing step (per round):**
- v1: @2000 req/s → record-loss
- v2: @2000 req/s → record-loss

**Crash points (OOM — recorded honestly, box auto-recovered):**
