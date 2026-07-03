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

| Row | Governed ceiling (req/s) | First failing step | Failure mode |
|---|--:|--:|---|
{{PHASE_A_SUMMARY}}

Pass = RSS slope ≈ 0 (final 3 min) **and** p99 < 2 s **and** persisted == completed. OOM rows were
ridden to the limit, recorded with time-to-OOM, and the box auto-recovered (EC2 stop/start).

## Per-row detail

{{ROWS}}

## Campaign timeline (latest)

```
{{TIMELINE}}
```
