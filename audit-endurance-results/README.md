# Audit-Endurance results (spec v2)

Head-to-head **audit durability** benchmark: does a gateway's audit record survive sustained
high load and a mid-run backend-database outage? Two independent passes, each with its own report
because streaming and non-streaming stress the gateway very differently.

```
audit-endurance-results/
├── streaming/                     SSE responses (~150 frames/response — high per-request work)
│   ├── REPORT-STREAMING.md        ← nexus new-build validation (nexus only; see below)
│   └── raw/  nexus-scanoff · nexus-scanon   (+ SOURCE.lock)
├── nostream/                      one JSON response per request (the cross-gateway comparison)
│   ├── REPORT-NOSTREAM.md         ← all gateways on unified components
│   └── raw/  nexus-scanoff · nexus-scanon · bifrost · litellm · agentgateway
└── BACKUP-oldbuild-singlemode/    prior single-mode run on the OLD build (archived, not deleted)
```

## The two passes — and why streaming is nexus-only

| | Gateways | Why |
|---|---|---|
| **streaming/** | **nexus only** (scan-off + scan-on) | The streaming benchmark's finding was that the *old* load generator was itself the SSE bottleneck. Only nexus was re-measured on the fixed generator (`87b26f0`). The other gateways' streaming data predates that fix → **generator-capped, not comparable** → deliberately excluded rather than shown on unequal footing. |
| **nostream/** | **all 5** (nexus-scanoff/scanon, bifrost, litellm, agentgateway) | Every gateway ran on the same unified components, so this is the fair cross-gateway comparison. |

## Components (both passes — unified new build)

Read from each `raw/SOURCE.lock` (authoritative):

- **nexus-gateway** `b065cffd` (main) — the **fixed** build: audit death-spiral fix (bounded
  publish-retry + spillblock back-pressure + byte-bounded queue), HealthTracker async single-writer,
  per-SSE-frame gjson fast-path.
- **nexus-loadtest** `87b26f0` (the only load generator) — parse optimization, sustains ~16k
  open-loop streaming on one box so the generator is not the bottleneck.
- **nexus-mock-provider** `83d4f939` — unique response id per request (litellm needs it; a constant
  id would collapse every spend-log upsert into one row).

`BACKUP-oldbuild-singlemode/` is the earlier run on nexus `66cc9b58` (develop, pre-fix) + the
un-optimized loadtest — kept for before/after context only, not part of the current deliverable.

## Reading the reports

Both reports are **neutral by construction**: they rank nothing, disclose the conflict of interest
(nexus builds and operates the rig and is one of the gateways under test), and classify **every**
non-PASS step by its actual numbers — OVERLOAD-TIMEOUT / RPS-DROP / GATEWAY-MELTDOWN / HIGH-LATENCY
/ RECORD-LOSS / OOM — so a bare "FAIL" is never mistaken for a crash. The headline metric is
Phase B **Lost = completed − persisted** (records the client was told succeeded but that never
reached durable storage).

## Regenerating a report

```bash
# from repo root
python3 scripts/bench/ae-compare.py --stream   audit-endurance-results/streaming/raw > audit-endurance-results/streaming/REPORT-STREAMING.md
python3 scripts/bench/ae-compare.py --nostream audit-endurance-results/nostream/raw  > audit-endurance-results/nostream/REPORT-NOSTREAM.md
```

The generator reads only `phaseA/steps.tsv` + `phaseB/rounds.tsv` (+ `SOURCE.lock`) under each
gateway dir; the per-rate `rss.csv` and phase reports are the raw evidence behind those summaries.
