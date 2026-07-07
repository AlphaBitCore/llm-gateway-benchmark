# Phase A — governed ceiling: mock

Open-loop arrival-rate steps, 300s each, profile `nonstream-550`, 2 rounds. Persistence ON.
A step PASSES only if all three hold: RSS slope ≈ 0 over the final 180s (|slope| < 50 MB/min),
p99 < 2000ms, and persisted/completed ≥ 0.999. No early abort: an OOM (mem ≥ 97% /
box unreachable) is recorded as verdict OOM with its time-to-OOM, the box auto-recovered (EC2 stop/start), and the run continues.

| round | rate req/s | verdict | fail mode | achieved rps | ok% | p99 ms | RSS base→end MB | slope MB/min | persisted/completed | host mem peak | gen cpu peak |
|---|--:|---|---|--:|--:|--:|--:|--:|--:|--:|--:|
| v1 | 24000 | PASS | - | 24000 | 100.0 | 8 | 724→210 | -34.57 | 0/7200000 (0.0000) | 5% | 41% |
| v1 | 32000 | PASS | - | 32000 | 100.0 | 254 | 192→241 | -123.17 | 0/9600000 (0.0000) | 8% | 100% |
| v1 | 40000 | FAIL | latency-runaway | 39999 | 100.0 | 3858 | 239→261 | -190.63 | 0/11999999 (0.0000) | 8% | 92% |
| v2 | 24000 | PASS | - | 24000 | 100.0 | 5 | 255→203 | -46.95 | 0/7200000 (0.0000) | 4% | 21% |
| v2 | 32000 | FAIL | latency-runaway | 32000 | 100.0 | 4341 | 203→244 | -241.10 | 0/9600000 (0.0000) | 8% | 100% |
| v2 | 40000 | FAIL | latency-runaway | 40000 | 100.0 | 6111 | 243→262 | -298.17 | 0/12000000 (0.0000) | 8% | 87% |
> ⚠ gen-cpu co-limit: vv1 @32000 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv1 @40000 req/s ran the generator at 92% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv2 @32000 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).

**Governed ceiling: 32000 req/s** — the highest open-loop rate that stayed bounded, sane, and complete.

**First failing step (per round):**
- v1: @40000 req/s → latency-runaway
- v2: @32000 req/s → latency-runaway

**Crash points (OOM — recorded honestly, box auto-recovered):**
