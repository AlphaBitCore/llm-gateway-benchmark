# Phase A — governed ceiling: litellm

Open-loop arrival-rate steps, 300s each, profile `stream-550`, 2 rounds. Persistence ON.
A step PASSES only if all three hold: RSS slope ≈ 0 over the final 180s (|slope| < 50 MB/min),
p99 < 2000ms, and persisted/completed ≥ 0.999. No early abort: an OOM (mem ≥ 97% /
box unreachable) is recorded as verdict OOM with its time-to-OOM, the box auto-recovered (EC2 stop/start), and the run continues.

| round | rate req/s | verdict | fail mode | achieved rps | ok% | p99 ms | RSS base→end MB | slope MB/min | persisted/completed | host mem peak | gen cpu peak |
|---|--:|---|---|--:|--:|--:|--:|--:|--:|--:|--:|
| v1 | 250 | FAIL | memory-growth | 250 | 44.2 | 119799 | 10260→13573 | 396.60 | 36084/75000 (0.4811) | 50% | 100% |
| v1 | 500 | FAIL | memory-growth | 482 | 21.5 | 130809 | 10260→13131 | 251.85 | 36107/144955 (0.2491) | 52% | 100% |
| v1 | 1000 | FAIL | memory-growth | 566 | 15.3 | 238551 | 10261→12852 | 136.19 | 35792/176574 (0.2027) | 51% | 100% |
| v1 | 2000 | FAIL | memory-growth | 546 | 15.8 | 309329 | 10261→12959 | 160.47 | 35414/185803 (0.1906) | 51% | 100% |
| v2 | 250 | FAIL | memory-growth | 250 | 44.0 | 119799 | 10261→13604 | 357.21 | 35557/75000 (0.4741) | 52% | 100% |
| v2 | 500 | FAIL | memory-growth | 497 | 20.4 | 125566 | 10260→13110 | 145.46 | 35853/149181 (0.2403) | 50% | 100% |
| v2 | 1000 | FAIL | memory-growth | 561 | 15.5 | 241696 | 10258→13011 | 152.19 | 35557/175096 (0.2031) | 52% | 100% |
| v2 | 2000 | FAIL | memory-growth | 546 | 15.9 | 317718 | 10261→12969 | 122.50 | 35558/185652 (0.1915) | 51% | 100% |
> ⚠ gen-cpu co-limit: vv1 @250 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv1 @500 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv1 @1000 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv1 @2000 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv2 @250 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv2 @500 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv2 @1000 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv2 @2000 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).

**No step passed** — even the lowest rate failed a criterion (see the fail-mode column).

**First failing step (per round):**
- v1: @250 req/s → memory-growth
- v2: @250 req/s → memory-growth

**Crash points (OOM — recorded honestly, box auto-recovered):**
