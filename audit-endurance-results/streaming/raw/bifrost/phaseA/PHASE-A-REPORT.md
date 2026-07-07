# Phase A — governed ceiling: bifrost

Open-loop arrival-rate steps, 120s each, profile `stream-550`, 1 rounds. Persistence ON.
A step PASSES only if all three hold: RSS slope ≈ 0 over the final 180s (|slope| < 50 MB/min),
p99 < 2000ms, and persisted/completed ≥ 0.999. No early abort: an OOM (mem ≥ 97% /
box unreachable) is recorded as verdict OOM with its time-to-OOM, the box auto-recovered (EC2 stop/start), and the run continues.

| round | rate req/s | verdict | fail mode | achieved rps | ok% | p99 ms | RSS base→end MB | slope MB/min | persisted/completed | host mem peak | gen cpu peak |
|---|--:|---|---|--:|--:|--:|--:|--:|--:|--:|--:|
| v1 | 2000 | FAIL | memory-growth | 1609 | 100.0 | 61210 | 317→16409 | 8294.73 | 11002/199043 (0.0553) | 55% | 53% |
| v1 | 4000 | FAIL | memory-growth | 1338 | 100.0 | 108265 | 332→16178 | 13704.22 | 11000/200569 (0.0548) | 54% | 100% |
| v1 | 8000 | FAIL | memory-growth | 745 | 99.9 | 133431 | 335→16973 | 5314.69 | 11000/198233 (0.0555) | 56% | 95% |
| v1 | 16000 | FAIL | memory-growth | 0 |  | 0 | 331→16712 | 8489.24 | 11000/199681 (0.0551) | 55% | 98% |
| v1 | 24000 | FAIL | memory-growth | 0 |  | 0 | 326→16947 | 13761.62 | 11000/200134 (0.0550) | 56% | 99% |
> ⚠ gen-cpu co-limit: vv1 @4000 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv1 @8000 req/s ran the generator at 95% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv1 @16000 req/s ran the generator at 98% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv1 @24000 req/s ran the generator at 99% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).

**No step passed** — even the lowest rate failed a criterion (see the fail-mode column).

**First failing step (per round):**
- v1: @2000 req/s → memory-growth

**Crash points (OOM — recorded honestly, box auto-recovered):**
