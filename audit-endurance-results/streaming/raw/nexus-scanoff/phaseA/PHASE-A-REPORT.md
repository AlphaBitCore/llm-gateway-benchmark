# Phase A — governed ceiling: nexus

Open-loop arrival-rate steps, 300s each, profile `stream-550`, 2 rounds. Persistence ON.
A step PASSES only if all three hold: RSS slope ≈ 0 over the final 180s (|slope| < 50 MB/min),
p99 < 2000ms, and persisted/completed ≥ 0.999. No early abort: an OOM (mem ≥ 97% /
box unreachable) is recorded as verdict OOM with its time-to-OOM, the box auto-recovered (EC2 stop/start), and the run continues.

| round | rate req/s | verdict | fail mode | achieved rps | ok% | p99 ms | RSS base→end MB | slope MB/min | persisted/completed | host mem peak | gen cpu peak |
|---|--:|---|---|--:|--:|--:|--:|--:|--:|--:|--:|
| v1 | 2000 | PASS | - | 2000 | 100.0 | 6 | 549→526 | 5.14 | 600002/600000 (1.0000) | 7% | 7% |
| v1 | 4000 | PASS | - | 4000 | 100.0 | 8 | 625→587 | 11.91 | 1200000/1200000 (1.0000) | 8% | 15% |
| v1 | 8000 | PASS | - | 8000 | 100.0 | 39 | 872→1169 | 40.34 | 2400000/2400000 (1.0000) | 10% | 28% |
| v1 | 16000 | FAIL | latency-runaway | 15984 | 57.8 | 10452 | 1188→10072 | -437.59 | 2802398/4795662 (0.5844) | 42% | 100% |
| v1 | 24000 | FAIL | latency-runaway | 23798 | 38.9 | 11108 | 1167→10471 | -75.50 | 2830705/7142600 (0.3963) | 45% | 99% |
| v2 | 2000 | PASS | - | 2000 | 100.0 | 6 | 928→525 | 15.56 | 600000/600000 (1.0000) | 8% | 9% |
| v2 | 4000 | PASS | - | 4000 | 100.0 | 8 | 661→631 | -13.92 | 1200000/1200000 (1.0000) | 7% | 15% |
| v2 | 8000 | PASS | - | 8000 | 100.0 | 28 | 756→999 | -5.44 | 2400000/2400000 (1.0000) | 11% | 27% |
| v2 | 16000 | FAIL | memory-growth | 15960 | 55.9 | 14188 | 863→9601 | 91.23 | 2706055/4788620 (0.5651) | 46% | 100% |
| v2 | 24000 | FAIL | memory-growth | 23494 | 38.9 | 10977 | 696→12194 | 410.03 | 2782923/7056028 (0.3944) | 48% | 100% |
> ⚠ gen-cpu co-limit: vv1 @16000 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv1 @24000 req/s ran the generator at 99% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv2 @16000 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv2 @24000 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).

**Governed ceiling: 8000 req/s** — the highest open-loop rate that stayed bounded, sane, and complete.

**First failing step (per round):**
- v1: @16000 req/s → latency-runaway
- v2: @16000 req/s → memory-growth

**Crash points (OOM — recorded honestly, box auto-recovered):**
