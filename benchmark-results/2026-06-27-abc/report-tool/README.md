# Report generator

`compare-gateways.py` builds the cross-gateway comparison in `../REPORT.md` directly from the
per-run JSON summaries under `../v<r>/<gateway>/<gateway>-<tier>/<gateway>/summary-*.json`.

Regenerate:
```bash
python3 compare-gateways.py ..            # -> prints REPORT.md to stdout
```
Peak = last (highest-concurrency) stage; both rounds (v1/v2) shown. When nexus runs are present
in the result set, it additionally emits the detailed Nexus-vs-Bifrost / no-loss-audit analysis.
