# Phase A — governed ceiling: agentgateway

Open-loop arrival-rate steps, 300s each, profile `stream-550`, 2 rounds. Persistence ON.
A step PASSES only if all three hold: RSS slope ≈ 0 over the final 180s (|slope| < 50 MB/min),
p99 < 2000ms, and persisted/completed ≥ 0.999. No early abort: an OOM (mem ≥ 97% /
box unreachable) is recorded as verdict OOM with its time-to-OOM, the box auto-recovered (EC2 stop/start), and the run continues.

| round | rate req/s | verdict | fail mode | achieved rps | ok% | p99 ms | RSS base→end MB | slope MB/min | persisted/completed | host mem peak | gen cpu peak |
|---|--:|---|---|--:|--:|--:|--:|--:|--:|--:|--:|
| v1 | 2000 | PASS | - | 2000 | 100.0 | 4 | 22→59 | -0.01 | 600000/600000 (1.0000) | 2% | 20% |
| v1 | 4000 | PASS | - | 4000 | 100.0 | 5 | 22→68 | 0.08 | 1200000/1200000 (1.0000) | 2% | 28% |
| v1 | 8000 | FAIL | memory-growth | 4683 | 97.8 | 182976 | 22→7772 | 82.82 | 1415297/1454656 (0.9729) | 28% | 100% |
| v1 | 16000 | FAIL | memory-growth | 5212 | 98.6 | 201850 | 22→8626 | 240.12 | 1697552/1725666 (0.9837) | 33% | 100% |
| v1 | 24000 | FAIL | memory-growth | 4538 | 98.2 | 256376 | 22→8590 | 148.65 | 1621075/1653608 (0.9803) | 30% | 100% |
| v2 | 2000 | PASS | - | 2000 | 100.0 | 5 | 22→63 | 0.75 | 600000/600000 (1.0000) | 2% | 13% |
| v2 | 4000 | PASS | - | 4000 | 100.0 | 5 | 22→70 | 0.21 | 1200000/1200000 (1.0000) | 2% | 24% |
| v2 | 8000 | FAIL | latency-runaway | 5332 | 98.2 | 166199 | 22→8202 | -205.35 | 1611262/1639769 (0.9826) | 34% | 100% |
| v2 | 16000 | FAIL | memory-growth | 4404 | 98.6 | 225968 | 22→8942 | 225.31 | 1468792/1495149 (0.9824) | 32% | 100% |
| v2 | 24000 | FAIL | memory-growth | 3983 | 98.4 | 241696 | 22→9062 | 155.49 | 1470171/1495304 (0.9832) | 32% | 100% |
> ⚠ gen-cpu co-limit: vv1 @8000 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv1 @16000 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv1 @24000 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv2 @8000 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv2 @16000 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).
> ⚠ gen-cpu co-limit: vv2 @24000 req/s ran the generator at 100% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit).

**Governed ceiling: 4000 req/s** — the highest open-loop rate that stayed bounded, sane, and complete.

**First failing step (per round):**
- v1: @8000 req/s → memory-growth
- v2: @8000 req/s → latency-runaway

**Crash points (OOM — recorded honestly, box auto-recovered):**
