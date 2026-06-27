# Report generator

The report generator lives at the repo's canonical path — **`scripts/bench/compare-gateways.py`**
— not duplicated here (one source of truth).

`REPORT.md` in this bundle was generated from the per-run JSON summaries under
`../v<r>/<gateway>/<gateway>-<tier>/<gateway>/summary-*.json`. Regenerate from the repo root:

```bash
python3 scripts/bench/compare-gateways.py benchmark-results/2026-06-27-abc > benchmark-results/2026-06-27-abc/REPORT.md
```

Peak = last (highest-concurrency) stage; both rounds (v1/v2) shown. When nexus runs are present in
the result set, it additionally emits the detailed Nexus-vs-Bifrost / no-loss-audit analysis.
