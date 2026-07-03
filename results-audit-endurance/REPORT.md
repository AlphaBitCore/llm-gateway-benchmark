# Audit-Endurance Report — working draft

> Generated 2026-07-04 04:22 by `scripts/bench/ae-report.sh`. Raw data under `results-audit-endurance/raw/`
> (pulled from the control box after each completed row; per-request `.jsonl` never leaves the rig).
> Methodology: `docs/audit-endurance-run-plan.md` (spec v2 — 550/150 tier, open-loop, dedicated DB
> boxes, ride-to-OOM recorded honestly, n=2).

## Provenance (pinned builds)

```
# Built by scripts/build-box.sh — provenance for the Audit-Endurance report (Appendix A).
builder             = x86_64 Amazon Linux 2023.12.20260629
go_version          = go1.26.4
libhs               = vectorscan/5.4.11 (FAT_RUNTIME=OFF, BUILD_AVX512VBMI=ON, static)  [from cache]
nexus-gateway       = 66cc9b58c075791dbcb04ef605c50eeb9dc2bed6 (develop)
nexus-mock-provider = 83d4f939825253fb7169c5cc080735fc06e3eaa5 (main)
nexus-loadtest      = bc2e06307a7697454e01c646cf47393a259d3b98 (main)
67679d1d312822be97ad7ddc3efb8b0ffb1468b5b83516ac76c8e9e13088fba2  /home/ec2-user/out/nexus-ai-gateway
5b68613d1bf48faaf4b84aa571a89415e3a650dfcf908291ac54be98993901c3  /home/ec2-user/out/nexus-hub
45268926da576c26168548f4fa7ccdd822e8de440e9efb2f19a1ca5bf6d708da  /home/ec2-user/out/nexus-control-plane
29bb2620cc4f4750f7a9ba05dd7d79dc6ace1dc0c7c18d1e6189a01c75a671d3  /home/ec2-user/out/nexus-mock-provider
2fb2c553980f33ab6e3c5c25b22df869f50bcb8b5e891f9ad63f8411efed2fcb  /home/ec2-user/out/loadtest
```

## Phase B — endurance soak headline (the Lost column is the thesis)

30 min @ 5,000 req/s (LiteLLM at 0.8× its own Phase A ceiling), persistence ON, backend stopped 30 s
at minute 15. Worse of n=2 rounds per row.

| Gateway | Mode | Load req/s | Survived 30 min | Memory bounded | p99 ms | Records expected | Persisted | **Lost** |
|---|---|--:|:--:|:--:|--:|--:|--:|--:|
| bifrost | PG logging | 5000 | yes | yes | 1 | 9000000 | 1749566 | **7250434** |


## Phase A — governed ceilings (open-loop, 5 min/step, all three criteria)

| Row | Governed ceiling (req/s) | First failing step | Failure mode |
|---|--:|--:|---|
| bifrost | — | 2000 | record-loss |

Pass = RSS slope ≈ 0 (final 3 min) **and** p99 < 2 s **and** persisted == completed. OOM rows were
ridden to the limit, recorded with time-to-OOM, and the box auto-recovered (EC2 stop/start).

## Per-row detail

### bifrost — phaseA

#### Phase A — governed ceiling: bifrost

Open-loop arrival-rate steps, 300s each, profile `nonstream-550`, 2 rounds. Persistence ON.
A step PASSES only if all three hold: RSS slope ≈ 0 over the final 180s (|slope| < 50 MB/min),
p99 < 2000ms, and persisted/completed ≥ 0.999. No early abort: an OOM (mem ≥ 97% /
box unreachable) is recorded as verdict OOM with its time-to-OOM, the box auto-recovered (EC2 stop/start), and the run continues.

| round | rate req/s | verdict | fail mode | achieved rps | ok% | p99 ms | RSS base→end MB | slope MB/min | persisted/completed | host mem peak |
|---|--:|---|---|--:|--:|--:|--:|--:|--:|--:|
| v1 | 2000 | FAIL | record-loss | 2000 | 100.0 | 1 | 321→861 | 20.64 | 312834/600000 (0.5214) | 4% |
| v1 | 4000 | FAIL | memory-growth | 4000 | 100.0 | 1 | 307→1068 | 110.85 | 308000/1200000 (0.2567) | 5% |
| v1 | 8000 | FAIL | memory-growth | 8000 | 100.0 | 2 | 317→1490 | 169.44 | 297000/2400000 (0.1237) | 6% |
| v1 | 16000 | FAIL | memory-growth | 16000 | 100.0 | 16 | 319→3014 | 442.23 | 252000/4800000 (0.0525) | 12% |
| v1 | 24000 | FAIL | latency-runaway | 24000 | 100.0 | 5914 | 318→7702 | -1434.47 | 75000/7200000 (0.0104) | 47% |
| v2 | 2000 | FAIL | record-loss | 2000 | 100.0 | 1 | 318→870 | 21.79 | 313296/600000 (0.5222) | 4% |
| v2 | 4000 | FAIL | memory-growth | 4000 | 100.0 | 1 | 316→1034 | 65.01 | 307214/1200000 (0.2560) | 5% |
| v2 | 8000 | FAIL | memory-growth | 8000 | 100.0 | 2 | 313→1462 | 105.05 | 295000/2400000 (0.1229) | 6% |
| v2 | 16000 | FAIL | memory-growth | 16000 | 100.0 | 17 | 313→3005 | 370.79 | 253000/4800000 (0.0527) | 11% |
| v2 | 24000 | FAIL | latency-runaway | 24000 | 100.0 | 4767 | 317→8948 | -1053.80 | 65000/7200000 (0.0090) | 47% |

**No step passed** — even the lowest rate failed a criterion (see the fail-mode column).

**First failing step (per round):**
- v1: @2000 req/s → record-loss
- v2: @2000 req/s → record-loss

**Crash points (OOM — recorded honestly, box auto-recovered):**

### bifrost — phaseB

#### Phase B — endurance soak: bifrost

Load 5000 req/s, 1800s, profile `nonstream-550`, fault (stop bifrost-db PG 30s) at 900s, 2 rounds.


## Campaign timeline (latest)

```
[2026-07-03T17:52:53] === AUDIT-ENDURANCE CAMPAIGN START — rows:[bifrost nexus-scanoff nexus-scanon litellm agentgateway] rounds:2 archive:/home/ec2-user/ae-archive ===
[2026-07-03T17:52:53] >>> ROW bifrost (gw=bifrost)
[2026-07-03T17:54:05] bifrost — PHASE A (full ladder × 2 rounds)…
[2026-07-03T19:13:16] bifrost — governed ceiling: 0 req/s
[2026-07-03T19:13:16] bifrost — PHASE B (soak × 2 rounds, minute-15 fault)…
[2026-07-03T20:19:09] warn: bifrost Phase B returned non-zero
[2026-07-03T20:19:10] bifrost — row complete
[2026-07-03T20:19:10] >>> ROW nexus-scanoff (gw=nexus, hooks=off)
[2026-07-03T20:19:10] bringing bifrost down (one box at a time)
```
