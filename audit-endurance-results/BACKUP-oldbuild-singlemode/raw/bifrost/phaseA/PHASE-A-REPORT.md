# Phase A — governed ceiling: bifrost

Open-loop arrival-rate steps, 300s each, profile `nonstream-550`, 2 rounds. Persistence ON.
A step PASSES only if all three hold: RSS slope ≈ 0 over the final 180s (|slope| < 50 MB/min),
p99 < 2000ms, and persisted/completed ≥ 0.999. No early abort: an OOM (mem ≥ 97% /
box unreachable) is recorded as verdict OOM with its time-to-OOM, the box auto-recovered (EC2 stop/start), and the run continues.

| round | rate req/s | verdict | fail mode | achieved rps | ok% | p99 ms | RSS base→end MB | slope MB/min | persisted/completed | host mem peak |
|---|--:|---|---|--:|--:|--:|--:|--:|--:|--:|
| v1 | 2000 | FAIL | record-loss | 2000 | 100.0 | 1 | 315→891 | 31.22 | 281187/600000 (0.4686) | 4% |
| v1 | 4000 | FAIL | memory-growth | 4000 | 100.0 | 1 | 317→1062 | 71.52 | 277000/1200000 (0.2308) | 5% |
| v1 | 8000 | FAIL | memory-growth | 8000 | 100.0 | 1 | 308→1454 | 120.11 | 270000/2400000 (0.1125) | 6% |
| v1 | 16000 | FAIL | memory-growth | 16000 | 100.0 | 12 | 316→2970 | 436.44 | 238000/4800000 (0.0496) | 11% |
| v1 | 24000 | FAIL | latency-runaway | 24000 | 100.0 | 5980 | 316→6782 | -1803.30 | 71000/7200000 (0.0099) | 47% |
| v2 | 2000 | FAIL | record-loss | 2000 | 100.0 | 1 | 317→893 | 37.48 | 280000/600000 (0.4667) | 4% |
| v2 | 4000 | FAIL | memory-growth | 4000 | 100.0 | 1 | 317→1071 | 53.66 | 276000/1200000 (0.2300) | 5% |
| v2 | 8000 | FAIL | memory-growth | 8000 | 100.0 | 1 | 317→1452 | 122.63 | 270000/2400000 (0.1125) | 6% |
| v2 | 16000 | FAIL | memory-growth | 16000 | 100.0 | 15 | 317→2988 | 522.57 | 234000/4800000 (0.0488) | 11% |
| v2 | 24000 | FAIL | latency-runaway | 24000 | 100.0 | 4505 | 299→6432 | -1101.28 | 71000/7200000 (0.0099) | 46% |

**No step passed** — even the lowest rate failed a criterion (see the fail-mode column).

**First failing step (per round):**
- v1: @2000 req/s → record-loss
- v2: @2000 req/s → record-loss

**Crash points (OOM — recorded honestly, box auto-recovered):**
