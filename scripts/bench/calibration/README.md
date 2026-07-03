# calibration/ — internal-only, never published

The in-flight `measure-audit-ceiling.sh` run (closed-loop concurrency, PG co-located on the gateway
box) is **methodologically incompatible with the Audit-Endurance report** and is labeled here as
CALIBRATION. It is **never published** — the report's numbers come only from the open-loop, dedicated-DB
harness (`phase-a-ceiling.sh`, `phase-b-soak.sh`, spec §2/§3).

Why closed-loop + co-located is wrong for the report (spec §2, §3):
- **Closed-loop self-throttles**: when the gateway slows, offered load drops, hiding the drain-rate
  failure the report is about. Phase A/B use open-loop (fixed arrival rate).
- **Co-located PG** makes the ceiling a gateway-vs-DB resource split, and stopping PG mid-run frees
  RAM/CPU on the gateway's own host — corrupting both the ceiling and the fault window.

## What the calibration run IS good for (its only uses)

1. **Shakedown** of the RSS monitor + auto-recovery tooling under a real unbounded-growth event.
2. **Provenance confirmation** that rows actually land in `request_logs` (open reconciliation
   precondition).
3. **Drain-rate band** for agentgateway → place Phase A's open-loop steps tightly around the ceiling
   (add intermediate steps if the band falls between the standard 2k/4k/8k/16k/24k).
4. **Nexus spool sizing input**: records/sec + bytes/record at load → `nexus_audit_spool_max_total_mb`
   (spec §4.1, ≥10× the 30s fault-window volume).

Drop the calibration run's `CEILING-REPORT.md` and `steps.tsv` here (or symlink the archive) and label
them clearly. Do not cite any of it in the deliverable report.
