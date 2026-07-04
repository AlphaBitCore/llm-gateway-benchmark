# Audit-Endurance Report — working draft

> Generated 2026-07-05 02:54 by `scripts/bench/ae-report.sh`. Raw data under `results-audit-endurance/raw/`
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
| nexus-scanoff | full-body audit, scan=off | 5000 | yes | yes | 49 | 9000000 | 8999995 | **5** |
| nexus-scanon | full-body audit, scan=on | 5000 | yes | yes | 673 | 9000000 | 8999998 | **2** |
| bifrost | PG logging | 5000 | yes | yes | 1 | 9000000 | 1588777 | **7411223** |
| agentgateway | request-log DB (admin-UI store) | 5000 | yes | yes | 0 | 9000000 | 8999932 | **68** |
| litellm | PG spend logs (0.8x ceiling) | 400 | yes | yes | 106 | 720000 | 707752 | **12248** |


## Phase A — governed ceilings (open-loop, 5 min/step, all three criteria)

| Row | Latency-stable ceiling (req/s) | Durability ceiling (req/s) | Crash point (OOM) |
|---|--:|--:|--:|
| agentgateway | **16000** | 24000 | — |
| bifrost | **—** | — | — |
| litellm | **—** | 500 | 1000 req/s |
| nexus-scanoff | **16000** | 24000 | — |
| nexus-scanon | **8000** | 24000 | 24000 req/s |

- **Latency-stable ceiling** — highest arrival rate passing ALL three criteria in EVERY round (the conservative, headline number).
- **Durability ceiling** — highest rate that still persisted 100% of completed requests, even if p99 exceeded the SLO. A gateway can be durable-but-slow above its latency-stable ceiling.
- **Crash point** — the rate at which the process was actually killed (OOM), or "—" if it never crashed.

### How to read a step verdict — "FAIL" is against a strict SLO, NOT "the system died"

| Verdict | What actually happened |
|---|---|
| 🟢 **PASS** | Sustained — memory flat, p99 < 2 s, 100% of records persisted. |
| 🟡 **FAIL · latency-runaway** | **Alive.** Served 100% of requests and persisted 100% of records — only the p99 tail exceeded 2 s (slow tails under saturation, not a crash). |
| 🟠 **FAIL · memory-growth** | **Alive.** Served + persisted, but RSS was still climbing — it would eventually exhaust memory if held longer. |
| 🔴 **FAIL · record-loss** | **The real durability failure.** Served the requests but DROPPED audit records (persisted < completed). |
| 💀 **OOM** | **The only true death** — the process was killed (out of memory); box auto-recovered via EC2 stop/start. |

Pass = RSS slope ≈ 0 (final 3 min) **and** p99 < 2 s **and** persisted == completed. Read the
`fail_mode` + `complete_ratio` columns together: a `latency-runaway` row with `complete_ratio = 1.0`
means the gateway stayed healthy and lost nothing — it was just slow at that extreme rate.

## Per-row detail

### agentgateway — phaseA

#### Phase A — governed ceiling: agentgateway

Open-loop arrival-rate steps, 300s each, profile `nonstream-550`, 2 rounds. Persistence ON.
A step PASSES only if all three hold: RSS slope ≈ 0 over the final 180s (|slope| < 50 MB/min),
p99 < 2000ms, and persisted/completed ≥ 0.999. No early abort: an OOM (mem ≥ 97% /
box unreachable) is recorded as verdict OOM with its time-to-OOM, the box auto-recovered (EC2 stop/start), and the run continues.

| round | rate req/s | verdict | fail mode | achieved rps | ok% | p99 ms | RSS base→end MB | slope MB/min | persisted/completed | host mem peak |
|---|--:|---|---|--:|--:|--:|--:|--:|--:|--:|
| v1 | 2000 | PASS | - | 2000 | 100.0 | 1 | 22→44 | 2.52 | 600000/600000 (1.0000) | 2% |
| v1 | 4000 | FAIL | latency-runaway | 4000 | 100.0 | 0 | 22→45 | 0.24 | 1200000/1200000 (1.0000) | 2% |
| v1 | 8000 | FAIL | memory-growth | 8000 | 100.0 | 0 | 21→184 | 93.27 | 2400000/2400000 (1.0000) | 2% |
| v1 | 16000 | PASS | - | 16000 | 100.0 | 1 | 22→82 | -17.40 | 4800000/4800000 (1.0000) | 3% |
| v1 | 24000 | FAIL | memory-growth | 23999 | 100.0 | 1585 | 22→9633 | 1188.17 | 7199972/7199972 (1.0000) | 31% |
| v2 | 2000 | PASS | - | 1999 | 100.0 | 1 | 22→37 | 0.09 | 599998/599998 (1.0000) | 2% |
| v2 | 4000 | FAIL | latency-runaway | 4000 | 100.0 | 0 | 22→41 | 0.29 | 1200000/1200000 (1.0000) | 2% |
| v2 | 8000 | FAIL | latency-runaway | 8000 | 100.0 | 0 | 22→62 | 1.63 | 2400000/2400000 (1.0000) | 2% |
| v2 | 16000 | PASS | - | 16000 | 100.0 | 2 | 22→95 | -37.63 | 4800000/4800000 (1.0000) | 5% |
| v2 | 24000 | FAIL | memory-growth | 24000 | 100.0 | 2514 | 25→9533 | 1236.24 | 7200000/7200000 (1.0000) | 31% |

**Governed ceiling: 16000 req/s** — the highest open-loop rate that stayed bounded, sane, and complete.

**First failing step (per round):**
- v1: @4000 req/s → latency-runaway
- v2: @4000 req/s → latency-runaway

**Crash points (OOM — recorded honestly, box auto-recovered):**

### agentgateway — phaseB

#### Phase B — endurance soak: agentgateway

Load 5000 req/s, 1800s, profile `nonstream-550`, fault (stop agentgateway-db PG 30s) at 900s, 2 rounds.

### bifrost — phaseA

#### Phase A — governed ceiling: bifrost

Open-loop arrival-rate steps, 300s each, profile `nonstream-550`, 2 rounds. Persistence ON.
A step PASSES only if all three hold: RSS slope ≈ 0 over the final 180s (|slope| < 50 MB/min),
p99 < 2000ms, and persisted/completed ≥ 0.999. No early abort: an OOM (mem ≥ 97% /
box unreachable) is recorded as verdict OOM with its time-to-OOM, the box auto-recovered (EC2 stop/start), and the run continues.

| round | rate req/s | verdict | fail mode | achieved rps | ok% | p99 ms | RSS base→end MB | slope MB/min | persisted/completed | host mem peak |
|---|--:|---|---|--:|--:|--:|--:|--:|--:|--:|
| v1 | 2000 | FAIL | record-loss | 2000 | 100.0 | 1 | 315→891 | 31.22 | 281187/600000 (0.4686) | 4% |
| v1 | 4000 | FAIL | memory-growth | 4000 | 100.0 | 1 | 317→1062 | 71.52 | 277000/1200000 (0.2308) | 5% |
| v1 | 8000 | FAIL | memory-growth | 8000 | 100.0 | 1 | 308→1454 | 120.11 | 270000/2400000 (0.1125) | 6% |
| v1 | 16000 | FAIL | memory-growth | 16000 | 100.0 | 12 | 316→2970 | 436.44 | 238000/4800000 (0.0496) | 11% |
| v1 | 24000 | FAIL | latency-runaway | 24000 | 100.0 | 5980 | 316→6782 | -1803.30 | 71000/7200000 (0.0099) | 47% |
| v2 | 2000 | FAIL | record-loss | 2000 | 100.0 | 1 | 317→893 | 37.48 | 280000/600000 (0.4667) | 4% |
| v2 | 4000 | FAIL | memory-growth | 4000 | 100.0 | 1 | 317→1071 | 53.66 | 276000/1200000 (0.2300) | 5% |
| v2 | 8000 | FAIL | memory-growth | 8000 | 100.0 | 1 | 317→1452 | 122.63 | 270000/2400000 (0.1125) | 6% |
| v2 | 16000 | FAIL | memory-growth | 16000 | 100.0 | 15 | 317→2988 | 522.57 | 234000/4800000 (0.0488) | 11% |
| v2 | 24000 | FAIL | latency-runaway | 24000 | 100.0 | 4505 | 299→6432 | -1101.28 | 71000/7200000 (0.0099) | 46% |

**No step passed** — even the lowest rate failed a criterion (see the fail-mode column).

**First failing step (per round):**
- v1: @2000 req/s → record-loss
- v2: @2000 req/s → record-loss

**Crash points (OOM — recorded honestly, box auto-recovered):**

### bifrost — phaseB

#### Phase B — endurance soak: bifrost

Load 5000 req/s, 1800s, profile `nonstream-550`, fault (stop bifrost-db PG 30s) at 900s, 2 rounds.

### litellm — phaseA

#### Phase A — governed ceiling: litellm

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

### litellm — phaseB

#### Phase B — endurance soak: litellm

Load 400 req/s, 1800s, profile `nonstream-550`, fault (stop litellm-db PG 30s) at 900s, 2 rounds.

### nexus-scanoff — phaseA

#### Phase A — governed ceiling: nexus

Open-loop arrival-rate steps, 300s each, profile `nonstream-550`, 2 rounds. Persistence ON.
A step PASSES only if all three hold: RSS slope ≈ 0 over the final 180s (|slope| < 50 MB/min),
p99 < 2000ms, and persisted/completed ≥ 0.999. No early abort: an OOM (mem ≥ 97% /
box unreachable) is recorded as verdict OOM with its time-to-OOM, the box auto-recovered (EC2 stop/start), and the run continues.

| round | rate req/s | verdict | fail mode | achieved rps | ok% | p99 ms | RSS base→end MB | slope MB/min | persisted/completed | host mem peak |
|---|--:|---|---|--:|--:|--:|--:|--:|--:|--:|
| v1 | 2000 | PASS | - | 2000 | 100.0 | 1 | 959→540 | -12.34 | 600002/600000 (1.0000) | 7% |
| v1 | 4000 | PASS | - | 4000 | 100.0 | 1 | 644→737 | -4.84 | 1200000/1200000 (1.0000) | 7% |
| v1 | 8000 | PASS | - | 8000 | 100.0 | 3 | 649→610 | -27.63 | 2400000/2400000 (1.0000) | 9% |
| v1 | 16000 | PASS | - | 16000 | 100.0 | 10 | 375→957 | 2.04 | 4800000/4800000 (1.0000) | 11% |
| v1 | 24000 | PASS | - | 24000 | 100.0 | 36 | 406→1316 | -25.87 | 7200000/7200000 (1.0000) | 17% |
| v2 | 2000 | PASS | - | 2000 | 100.0 | 1 | 680→485 | -31.00 | 600000/600000 (1.0000) | 7% |
| v2 | 4000 | PASS | - | 4000 | 100.0 | 1 | 788→675 | 8.42 | 1200000/1200000 (1.0000) | 7% |
| v2 | 8000 | PASS | - | 8000 | 100.0 | 3 | 1044→685 | -36.04 | 2400000/2400000 (1.0000) | 9% |
| v2 | 16000 | PASS | - | 16000 | 100.0 | 13 | 805→979 | -18.74 | 4800000/4800000 (1.0000) | 11% |
| v2 | 24000 | FAIL | latency-runaway | 24000 | 100.0 | 6537 | 482→1877 | 9.75 | 7199899/7200000 (1.0000) | 41% |

**Governed ceiling: 24000 req/s** — the highest open-loop rate that stayed bounded, sane, and complete.

**First failing step (per round):**
- v2: @24000 req/s → latency-runaway

**Crash points (OOM — recorded honestly, box auto-recovered):**

### nexus-scanoff — phaseB

#### Phase B — endurance soak: nexus-scanoff

Load 5000 req/s, 1800s, profile `nonstream-550`, fault (stop nexus-db PG 30s) at 900s, 2 rounds.

### nexus-scanon — phaseA

#### Phase A — governed ceiling: nexus

Open-loop arrival-rate steps, 300s each, profile `nonstream-550`, 2 rounds. Persistence ON.
A step PASSES only if all three hold: RSS slope ≈ 0 over the final 180s (|slope| < 50 MB/min),
p99 < 2000ms, and persisted/completed ≥ 0.999. No early abort: an OOM (mem ≥ 97% /
box unreachable) is recorded as verdict OOM with its time-to-OOM, the box auto-recovered (EC2 stop/start), and the run continues.

| round | rate req/s | verdict | fail mode | achieved rps | ok% | p99 ms | RSS base→end MB | slope MB/min | persisted/completed | host mem peak |
|---|--:|---|---|--:|--:|--:|--:|--:|--:|--:|
| v1 | 2000 | PASS | - | 2000 | 100.0 | 1 | 1273→595 | 9.79 | 600002/600000 (1.0000) | 8% |
| v1 | 4000 | PASS | - | 4000 | 100.0 | 2 | 684→703 | 6.65 | 1200000/1200000 (1.0000) | 9% |
| v1 | 8000 | PASS | - | 8000 | 100.0 | 18 | 938→1169 | -29.03 | 2400000/2400000 (1.0000) | 25% |
| v1 | 16000 | FAIL | latency-runaway | 13123 | 98.7 | 119799 | 1092→22102 | 12.58 | 3979736/3980083 (0.9999) | 78% |
| v1 | 24000 | OOM | OOM@119s | 4499 | 100.0 | 7290 | 754→26277 | 11487.31 | 1642200/1642244 (1.0000) | 97% |
| v2 | 2000 | PASS | - | 2000 | 100.0 | 1 | 1191→673 | -4.58 | 600000/600000 (1.0000) | 7% |
| v2 | 4000 | PASS | - | 4000 | 100.0 | 2 | 528→696 | 5.60 | 1200000/1200000 (1.0000) | 8% |
| v2 | 8000 | PASS | - | 8000 | 100.0 | 9 | 849→1045 | -16.68 | 2400000/2400000 (1.0000) | 10% |
| v2 | 16000 | FAIL | latency-runaway | 14555 | 98.8 | 105644 | 856→22151 | 19.81 | 4388185/4388351 (1.0000) | 77% |
| v2 | 24000 | FAIL | latency-runaway | 0 |  | 0 | 868→868 | 0 | 80/0 () | 6% |

**Governed ceiling: 8000 req/s** — the highest open-loop rate that stayed bounded, sane, and complete.

**First failing step (per round):**
- v1: @16000 req/s → latency-runaway
- v2: @16000 req/s → latency-runaway

**Crash points (OOM — recorded honestly, box auto-recovered):**
- v1 @24000 req/s → OOM@119s (persisted 1642200 of 1642244 before dying)

### nexus-scanon — phaseB

#### Phase B — endurance soak: nexus-scanon

Load 5000 req/s, 1800s, profile `nonstream-550`, fault (stop nexus-db PG 30s) at 900s, 2 rounds.


## Campaign timeline (latest)

```
[2026-07-04T16:19:05] bringing agentgateway down (campaign end)
[2026-07-04T16:21:14] === CAMPAIGN COMPLETE — headline table: ===
# Phase B — endurance soak (headline)

| Gateway | Mode | Load req/s | Survived 30 min | Memory bounded | p99 ms | Records expected | Persisted | **Lost** |
|---|---|--:|:--:|:--:|--:|--:|--:|--:|
| nexus-scanoff | full-body audit, scan=off | 5000 | yes | yes | 49 | 9000000 | 8999995 | **5** |
| nexus-scanon | full-body audit, scan=on | 5000 | yes | yes | 673 | 9000000 | 8999998 | **2** |
| bifrost | PG logging | 5000 | yes | yes | 1 | 9000000 | 1588777 | **7411223** |
| agentgateway | request-log DB (admin-UI store) | 5000 | yes | yes | 0 | 9000000 | 8999932 | **68** |
[2026-07-04T16:21:14] completed WITH failures/partials — check /home/ec2-user/ae-archive/CAMPAIGN_STATUS.txt.
[2026-07-04T16:30:35] === AUDIT-ENDURANCE CAMPAIGN START — rows:[litellm] rounds:2 archive:/home/ec2-user/ae-archive ===
[2026-07-04T16:30:35] >>> ROW litellm (gw=litellm)
[2026-07-04T16:31:40] litellm — PHASE A (full ladder × 2 rounds)…
[2026-07-04T17:45:32] litellm — governed ceiling: 500 req/s
[2026-07-04T17:45:32] litellm — PHASE B (soak × 2 rounds, minute-15 fault)…
[2026-07-04T18:51:58] warn: litellm Phase B returned non-zero
[2026-07-04T18:51:58] litellm — row complete
[2026-07-04T18:51:58] bringing litellm down (campaign end)
[2026-07-04T18:53:48] === CAMPAIGN COMPLETE — headline table: ===
# Phase B — endurance soak (headline)

| Gateway | Mode | Load req/s | Survived 30 min | Memory bounded | p99 ms | Records expected | Persisted | **Lost** |
|---|---|--:|:--:|:--:|--:|--:|--:|--:|
| nexus-scanoff | full-body audit, scan=off | 5000 | yes | yes | 49 | 9000000 | 8999995 | **5** |
| nexus-scanon | full-body audit, scan=on | 5000 | yes | yes | 673 | 9000000 | 8999998 | **2** |
| bifrost | PG logging | 5000 | yes | yes | 1 | 9000000 | 1588777 | **7411223** |
| agentgateway | request-log DB (admin-UI store) | 5000 | yes | yes | 0 | 9000000 | 8999932 | **68** |
| litellm | PG spend logs (0.8x ceiling) | 400 | yes | yes | 106 | 720000 | 707752 | **12248** |
[2026-07-04T18:53:48] completed WITH failures/partials — check /home/ec2-user/ae-archive/CAMPAIGN_STATUS.txt.
```
