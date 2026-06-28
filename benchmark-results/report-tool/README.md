# Report generator

The report generator lives at the repo's canonical path — **`scripts/bench/compare-gateways.py`**
— not duplicated here (one source of truth).

`REPORT.md` was generated from the per-run JSON summaries under
`v<r>/<gateway>/<gateway>-<tier>/<gateway>/summary-*.json`. Regenerate from the repo root:

```bash
python3 scripts/bench/compare-gateways.py benchmark-results > benchmark-results/REPORT.md
```

Peak metric: non-streaming = last (highest-concurrency) stage; **streaming = the max-throughput
(knee) stage** — SSE saturation throughput is noisy run-to-run, so the knee is the stable number.
Both rounds (v1/v2) shown. nexus appears as two rows per tier (hooks-off / hooks-on). The default
output is the cross-gateway comparison; the legacy Nexus-vs-Bifrost / no-loss-audit deep-dive is
opt-in via `NEXUS_DEEP=1` (it expects bodies-off nexus runs).
