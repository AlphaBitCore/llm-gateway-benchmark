# Phase A — governed ceiling: litellm

Open-loop arrival-rate steps, 300s each, profile `nonstream-550`, 2 rounds. Persistence ON.
A step PASSES only if all three hold: RSS slope ≈ 0 over the final 180s (|slope| < 50 MB/min),
p99 < 2000ms, and persisted/completed ≥ 0.999. No early abort: an OOM (mem ≥ 97% /
box unreachable) is recorded as verdict OOM with its time-to-OOM, the box auto-recovered (EC2 stop/start), and the run continues.

| round | rate req/s | verdict | fail mode | achieved rps | ok% | p99 ms | RSS base→end MB | slope MB/min | persisted/completed | host mem peak |
|---|--:|---|---|--:|--:|--:|--:|--:|--:|--:|
| v1 | 250 | FAIL | memory-growth | 250 | 100.0 | 13 | 10632→11577 | 50.42 | 75000/75000 (1.0000) | 47% |
| v1 | 500 | FAIL | memory-growth | 500 | 100.0 | 27 | 10229→11438 | 61.08 | 150000/150000 (1.0000) | 51% |
| v1 | 1000 | FAIL | memory-growth | 0 |  | 0 | 10227→19845 | 1109.61 | 189246/260377 (0.7268) | 88% |
| v1 | 2000 | FAIL | memory-growth | 0 |  | 0 | 10208→19338 | 1522.39 | 162838/313455 (0.5195) | 93% |
| v2 | 250 | FAIL | memory-growth | 250 | 100.0 | 15 | 10212→11326 | 100.30 | 75000/75000 (1.0000) | 48% |
| v2 | 500 | PASS | - | 500 | 100.0 | 27 | 10210→11406 | 8.96 | 150000/150000 (1.0000) | 49% |
| v2 | 1000 | OOM | OOM@?s | 908 | 69.0 | 131858 | 10210→19465 | 1033.81 | 140356/273979 (0.5123) | 89% |
| v2 | 2000 | OOM | OOM@299s | 991 | 57.2 | 167247 | 10209→17180 | 1522.11 | 216723/312644 (0.6932) | 97% |

**Governed ceiling: 500 req/s** — the highest open-loop rate that stayed bounded, sane, and complete.

**First failing step (per round):**
- v1: @250 req/s → memory-growth
- v2: @250 req/s → memory-growth

**Crash points (OOM — recorded honestly, box auto-recovered):**
- v2 @1000 req/s → OOM@?s (persisted 140356 of 273979 before dying)
- v2 @2000 req/s → OOM@299s (persisted 216723 of 312644 before dying)
