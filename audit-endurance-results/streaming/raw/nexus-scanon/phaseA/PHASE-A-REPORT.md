# Phase A — governed ceiling: nexus

Open-loop arrival-rate steps, 300s each, profile `stream-550`, 2 rounds. Persistence ON.
A step PASSES only if all three hold: RSS slope ≈ 0 over the final 180s (|slope| < 50 MB/min),
p99 < 2000ms, and persisted/completed ≥ 0.999. No early abort: an OOM (mem ≥ 97% /
box unreachable) is recorded as verdict OOM with its time-to-OOM, the box auto-recovered (EC2 stop/start), and the run continues.

| round | rate req/s | verdict | fail mode | achieved rps | ok% | p99 ms | RSS base→end MB | slope MB/min | persisted/completed | host mem peak | gen cpu peak |
|---|--:|---|---|--:|--:|--:|--:|--:|--:|--:|--:|
| v1 | 2000 | PASS | - | 2000 | 100.0 | 6 | 506→831 | -12.35 | 600002/600000 (1.0000) | 6% | 100% |
| v1 | 4000 | PASS | - | 4000 | 100.0 | 8 | 764→733 | -6.95 | 1200000/1200000 (1.0000) | 9% | 10% |
| v1 | 8000 | PASS | - | 8000 | 100.0 | 40 | 845→1428 | 25.42 | 2400000/2400000 (1.0000) | 14% | 20% |
| v1 | 16000 | FAIL | memory-growth | 16000 | 62.9 | 4022 | 934→11044 | 137.97 | 3014402/4800000 (0.6280) | 41% | 100% |
| v1 | 24000 | FAIL | memory-growth | 23907 | 38.7 | 6275 | 648→10855 | 178.56 | 2819306/7173521 (0.3930) | 43% | 99% |
| v2 | 2000 | PASS | - | 2000 | 100.0 | 6 | 1514→829 | 20.71 | 600000/600000 (1.0000) | 8% | 100% |
| v2 | 4000 | PASS | - | 4000 | 100.0 | 9 | 914→706 | 5.17 | 1200000/1200000 (1.0000) | 8% | 8% |
| v2 | 8000 | PASS | - | 8000 | 100.0 | 31 | 1348→1112 | -5.51 | 2400000/2400000 (1.0000) | 13% | 15% |
| v2 | 16000 | FAIL | memory-growth | 16000 | 59.2 | 5488 | 717→10699 | 61.22 | 2855820/4800000 (0.5950) | 44% | 100% |
| v2 | 24000 | FAIL | latency-runaway | 23327 | 40.0 | 12222 | 852→10181 | 40.37 | 2808380/7008418 (0.4007) | 42% | 91% |
> ⚠ gen-cpu co-limit: vv1 @2000 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv1 @16000 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv1 @24000 req/s ran the generator at 99% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv2 @2000 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv2 @16000 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv2 @24000 req/s ran the generator at 91% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).

**Governed ceiling: 8000 req/s** — the highest open-loop rate that stayed bounded, sane, and complete.

**First failing step (per round):**
- v1: @16000 req/s → memory-growth
- v2: @16000 req/s → memory-growth

**Crash points (OOM — recorded honestly, box auto-recovered):**
