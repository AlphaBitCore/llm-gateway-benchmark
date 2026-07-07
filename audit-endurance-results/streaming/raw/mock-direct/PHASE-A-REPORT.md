# Phase A — governed ceiling: mock

Open-loop arrival-rate steps, 300s each, profile `stream-550`, 2 rounds. Persistence ON.
A step PASSES only if all three hold: RSS slope ≈ 0 over the final 180s (|slope| < 50 MB/min),
p99 < 2000ms, and persisted/completed ≥ 0.999. No early abort: an OOM (mem ≥ 97% /
box unreachable) is recorded as verdict OOM with its time-to-OOM, the box auto-recovered (EC2 stop/start), and the run continues.

| round | rate req/s | verdict | fail mode | achieved rps | ok% | p99 ms | RSS base→end MB | slope MB/min | persisted/completed | host mem peak | gen cpu peak |
|---|--:|---|---|--:|--:|--:|--:|--:|--:|--:|--:|
| v1 | 8000 | PASS | - | 8000 | 100.0 | 5 | 143→181 | -0.26 | 0/2400000 (0.0000) | 2% | 24% |
| v1 | 12000 | PASS | - | 12000 | 100.0 | 8 | 150→189 | -1.15 | 0/3600000 (0.0000) | 3% | 35% |
| v1 | 16000 | PASS | - | 16000 | 100.0 | 14 | 150→205 | -1.99 | 0/4800000 (0.0000) | 3% | 44% |
| v1 | 20000 | FAIL | memory-growth | 19941 | 100.0 | 31260 | 156→2252 | 197.32 | 0/5983367 (0.0000) | 10% | 100% |
| v2 | 8000 | PASS | - | 8000 | 100.0 | 6 | 1696→195 | 0.52 | 0/2400000 (0.0000) | 7% | 24% |
| v2 | 12000 | PASS | - | 11999 | 100.0 | 9 | 170→206 | 1.90 | 0/3599995 (0.0000) | 3% | 37% |
| v2 | 16000 | PASS | - | 16000 | 100.0 | 25 | 175→216 | 2.82 | 0/4800000 (0.0000) | 4% | 100% |
| v2 | 20000 | FAIL | latency-runaway | 20000 | 100.0 | 29163 | 170→433 | -147.97 | 0/6000000 (0.0000) | 11% | 100% |
> ⚠ gen-cpu co-limit: vv1 @20000 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv2 @16000 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv2 @20000 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).

**Governed ceiling: 16000 req/s** — the highest open-loop rate that stayed bounded, sane, and complete.

**First failing step (per round):**
- v1: @20000 req/s → memory-growth
- v2: @20000 req/s → latency-runaway

**Crash points (OOM — recorded honestly, box auto-recovered):**
