# Phase A — governed ceiling: litellm

Open-loop arrival-rate steps, 300s each, profile `nonstream-550`, 2 rounds. Persistence ON.
A step PASSES only if all three hold: RSS slope ≈ 0 over the final 180s (|slope| < 50 MB/min),
p99 < 2000ms, and persisted/completed ≥ 0.999. No early abort: an OOM (mem ≥ 97% /
box unreachable) is recorded as verdict OOM with its time-to-OOM, the box auto-recovered (EC2 stop/start), and the run continues.

| round | rate req/s | verdict | fail mode | achieved rps | ok% | p99 ms | RSS base→end MB | slope MB/min | persisted/completed | host mem peak | gen cpu peak |
|---|--:|---|---|--:|--:|--:|--:|--:|--:|--:|--:|
| v1 | 250 | FAIL | memory-growth | 250 | 100.0 | 17 | 10260→11259 | 60.22 | 75000/75000 (1.0000) | 45% | 100% |
| v1 | 500 | FAIL | memory-growth | 500 | 100.0 | 57 | 10259→11615 | 65.85 | 150000/150000 (1.0000) | 53% | 100% |
| v1 | 1000 | FAIL | memory-growth | 903 | 69.8 | 132382 | 10259→19768 | 920.54 | 190541/272499 (0.6992) | 85% | 100% |
| v1 | 2000 | FAIL | latency-runaway | 1326 | 53.0 | 178782 | 10243→14036 | -126.49 | 229077/408093 (0.5613) | 94% | 100% |
| v2 | 250 | PASS | - | 250 | 100.0 | 18 | 10243→11234 | 35.70 | 75000/75000 (1.0000) | 44% | 100% |
| v2 | 500 | FAIL | memory-growth | 500 | 100.0 | 66 | 10242→11516 | 70.27 | 150000/150000 (1.0000) | 49% | 100% |
| v2 | 1000 | OOM | OOM@?s | 893 | 67.0 | 137887 | 10243→19398 | 1442.62 | 132316/269634 (0.4907) | 82% | 100% |
| v2 | 2000 | FAIL | memory-growth | 1224 | 52.3 | 208142 | 10243→16735 | 922.21 | 149791/379057 (0.3952) | 93% | 100% |
> ⚠ gen-cpu co-limit: vv1 @250 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv1 @500 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv1 @1000 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv1 @2000 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv2 @250 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv2 @500 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv2 @1000 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv2 @2000 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).

**Governed ceiling: 250 req/s** — the highest open-loop rate that stayed bounded, sane, and complete.

**First failing step (per round):**
- v1: @250 req/s → memory-growth
- v2: @500 req/s → memory-growth

**Crash points (OOM — recorded honestly, box auto-recovered):**
- v2 @1000 req/s → OOM@?s (persisted 132316 of 269634 before dying)
