# Audit-Endurance Report — working draft

> Generated {{DATE}} by `scripts/bench/ae-report.sh`. Raw data under `results-audit-endurance/raw/`
> (pulled from the control box after each completed row; per-request `.jsonl` never leaves the rig).
> Methodology: `docs/audit-endurance-run-plan.md` (spec v2 — 550/150 tier, open-loop, dedicated DB
> boxes, ride-to-OOM recorded honestly, n=2).

## Provenance (pinned builds)

```
{{PROVENANCE}}
```

## Phase B — endurance soak headline (the Lost column is the thesis)

30 min @ 5,000 req/s (LiteLLM at 0.8× its own Phase A ceiling), persistence ON, backend stopped 30 s
at minute 15. Worse of n=2 rounds per row.

{{HEADLINE}}

## Phase A — governed ceilings (open-loop, 5 min/step, all three criteria)

| Row | Latency-stable ceiling (req/s) | Durability ceiling (req/s) | Crash point (OOM) |
|---|--:|--:|--:|
{{PHASE_A_SUMMARY}}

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

{{ROWS}}

## Campaign timeline (latest)

```
{{TIMELINE}}
```
