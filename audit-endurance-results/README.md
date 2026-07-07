# Audit-Endurance results (spec v2)

Head-to-head **audit durability** benchmark: does a gateway's audit record survive sustained
high load and a mid-run backend-database outage? Two independent passes, each with its own report
because streaming and non-streaming stress the gateway very differently.

```
audit-endurance-results/
├── nostream/                      one JSON response per request
│   ├── REPORT-NOSTREAM.md         ← all 5 gateways
│   └── raw/  nexus-scanoff · nexus-scanon · bifrost · litellm · agentgateway · mock-direct
└── streaming/                     SSE responses (~150 frames/response — high per-request work)
    ├── REPORT-STREAMING.md        ← all 5 gateways
    └── raw/  nexus-scanoff · nexus-scanon · bifrost · litellm · agentgateway · mock-direct
```

## The two passes

Both are full **5-gateway** cross-gateway comparisons (nexus-scanoff, nexus-scanon, bifrost, litellm,
agentgateway), each on identical components. They are separate reports because streaming and
non-streaming stress the gateway very differently: streaming sends ~150 SSE frames per response, so
per-request work is far higher and clean ceilings are much lower.

Each pass carries a **`mock-direct`** baseline (loadtest → mock, no gateway) that establishes the
generator + mock ceiling, so the report can show the gateway walls are the gateways', not the harness's
— on the streaming pass the baseline sustains ~2× the highest gateway ceiling, so where a gateway melts
down (e.g. RSS ballooning to 7–16 GB), that is the gateway's own limit, not a generator shortfall.

## Components (identical for every gateway)

Read from each `raw/SOURCE.lock` (authoritative). The same generator and mock drove every gateway, on
the same instance type, OS, and tuning:

- **nexus-loadtest** `87b26f0` — the only load generator; sustains well above every gateway ceiling
  measured here (see each report's baseline section), so the generator is not the bottleneck.
- **nexus-mock-provider** `83d4f939` — shared mock upstream, unique response id per request (litellm
  needs it; a constant id would collapse every spend-log upsert into one row).
- **nexus-gateway** `b065cffd` — the nexus build under test.

## Reading the reports

Both reports are **neutral by construction**: they rank nothing, disclose the conflict of interest
(the nexus team builds and operates the rig and nexus is one of the gateways under test), give the
per-request capability of each gateway so unequal work is never mistaken for inefficiency, and classify
**every** non-PASS step by its actual numbers — OVERLOAD-TIMEOUT / RPS-DROP / GATEWAY-MELTDOWN /
MEMORY-GROWTH / HIGH-LATENCY / RECORD-LOSS / OOM — so a bare "FAIL" is never mistaken for a crash. The
headline metric is Phase B **Lost = completed − persisted** (records the client was told succeeded but
that never reached durable storage).

## Regenerating a report

```bash
# from repo root
python3 scripts/bench/ae-compare.py --stream   audit-endurance-results/streaming/raw > audit-endurance-results/streaming/REPORT-STREAMING.md
python3 scripts/bench/ae-compare.py --nostream audit-endurance-results/nostream/raw  > audit-endurance-results/nostream/REPORT-NOSTREAM.md
```

The generator reads only `phaseA/steps.tsv` + `phaseB/rounds.tsv` (+ `SOURCE.lock`) under each
gateway dir; the per-rate `rss.csv` and phase reports are the raw evidence behind those summaries.
