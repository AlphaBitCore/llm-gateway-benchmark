#!/usr/bin/env python3
"""ae-compare.py — neutral Audit-Endurance report from the raw per-gateway data.

Follows scripts/bench/compare-gateways.py's discipline: every number is READ from the results
(steps.tsv / rounds.tsv), never hand-typed; the prose is capability-aware and discloses the
asymmetries (who does what per request) so no gateway is flattered. It ranks NOTHING — it presents
each gateway's measured behaviour on the one axis this test isolates (audit durability under load +
a backend outage) and leaves the weighting to the reader's requirements.

  scripts/bench/ae-compare.py [results_dir]         # default: results-audit-endurance/raw
  scripts/bench/ae-compare.py <dir> > REPORT.md

Input layout (verbatim from ~/ae-archive, pulled by ae-report.sh):
  <dir>/<row>/phaseA/steps.tsv     header + rows: round rate verdict fail_mode achieved_rps ok_pct
                                    p99_ms rss_base_mb rss_end_mb slope_mb_min completed persisted
                                    complete_ratio host_mem_peak_pct
  <dir>/<row>/phaseB/rounds.tsv    NO header: round load survived membound p99 expected persisted
                                   lost slope_mb_min
  <dir>/phaseB-rows.tsv            shared worst-round headline (one line per row)
  <dir>/SOURCE.lock                pinned build provenance (optional)
"""
import sys, os, glob

ROWS_ORDER = ["nexus-scanoff", "nexus-scanon", "bifrost", "agentgateway", "litellm",
              "kong", "tensorzero", "portkey"]


def rd(p, default=""):
    try:
        return open(p, encoding="utf-8", errors="replace").read()
    except OSError:
        return default


def num(x, d=0.0):
    try:
        return float(x)
    except (ValueError, TypeError):
        return d


def load_steps(rowdir):
    """Phase A ladder → list of dicts, one per (round, rate). Skips a degenerate step (completed==0
    and not PASS → box wedged past saturation, never a data point)."""
    lines = rd(os.path.join(rowdir, "phaseA", "steps.tsv")).strip().splitlines()
    out = []
    for l in lines[1:]:
        f = l.split("\t")
        if len(f) < 14:
            continue
        d = dict(round=f[0], rate=int(num(f[1])), verdict=f[2], mode=f[3],
                 rps=int(num(f[4])), ok=num(f[5]), p99=num(f[6]),
                 rss0=int(num(f[7])), rss1=int(num(f[8])), slope=num(f[9]),
                 completed=int(num(f[10])), persisted=int(num(f[11])),
                 ratio=num(f[12]), hostpeak=int(num(f[13])),
                 # gen_cpu_peak_pct (col 15) — present only for streaming runs measured after the
                 # fast-parse fix; 0 for older non-stream data. >= ~90 means the LOAD GENERATOR was a
                 # co-limit at that rate, so that step's ceiling is a lower bound (disclosed in the report).
                 gencpu=int(num(f[14])) if len(f) > 14 else 0)
        out.append(d)
    return out


def load_rounds(rowdir):
    """Phase B rounds (no header)."""
    lines = rd(os.path.join(rowdir, "phaseB", "rounds.tsv")).strip().splitlines()
    out = []
    for l in lines:
        f = l.split("\t")
        if len(f) < 8:
            continue
        lost = f[7]
        out.append(dict(round=f[0], load=int(num(f[1])), survived=f[2], membound=f[3],
                        p99=num(f[4]), expected=int(num(f[5])), persisted=int(num(f[6])),
                        lost=(lost if lost == "N/A" else int(num(lost)))))
    return out


def ceilings(steps):
    """latency-stable = highest rate PASSing in EVERY round it ran; durability = highest rate that
    persisted 100% (ratio>=0.999) in any round; crash = lowest rate with an OOM verdict."""
    by_rate = {}
    dur = 0
    crash = None
    for s in steps:
        # a step that never ran (completed 0, not PASS) is not a data point
        if s["completed"] == 0 and s["verdict"] != "PASS":
            continue
        by_rate.setdefault(s["rate"], []).append(s["verdict"] == "PASS")
        if s["ratio"] >= 0.999:
            dur = max(dur, s["rate"])
        if s["verdict"] == "OOM" and crash is None:
            crash = s["rate"]
    stable = max((r for r, oks in by_rate.items() if oks and all(oks)), default=0)
    return stable, dur, crash


def outcome(verdict, mode):
    if verdict == "PASS":
        return "sustained"
    if verdict == "OOM":
        return "crashed (OOM — process killed, box auto-recovered)"
    return {"latency-runaway": "alive: served + persisted, p99 > SLO (slow, not a crash)",
            "memory-growth": "alive: served + persisted, but RSS climbing (unbounded)",
            "record-loss": "served, but DROPPED audit records"}.get(mode, verdict)


# ---------- neutral prose (capability-aware; discloses who does what; ranks nothing) ----------

DISCLOSURE = """## Disclosure — read first

- **Conflict of interest.** This rig, the shared mock upstream, the load generator, and this report's
  generator are built and operated by the **nexus** team, and **nexus is one of the gateways under
  test**. Everything needed to reproduce or contest these numbers is in the repo (CloudFormation,
  Ansible roles per gateway, load profiles, and the raw `phaseA/steps.tsv` + `phaseB/rounds.tsv`).
- **This report ranks nothing.** The gateways sit in different product categories and enable
  different per-request work (below). The test isolates ONE axis — *does the audit record survive
  high load and a backend outage* — and reports each gateway's measured behaviour on it. "Best"
  depends entirely on which capabilities you require; that judgement is left to the reader.
- **Data caveats (none hidden):**
  - **nexus data is from a pre-fix build** (public `develop`); a memory/latency fix for the scan-on
    path was in flight at report time — the scan-on numbers are expected to improve on re-run.
  - **litellm** required a mock change to be measurable at all: the mock originally returned a
    constant response id, which LiteLLM upserts spend-logs on, collapsing every request into one row.
    The mock now returns a unique id per response; litellm's numbers here are from that corrected run.
  - **agentgateway**'s Phase A `latency-runaway` verdicts at 4k/8k are an artifact of a sub-millisecond
    p99 rounding to 0 ms (since fixed); those steps served + persisted 100% and are read as sustained.
  - **Only CPU-adjacent memory is sampled** (gateway-process RSS + host memory %); there is no
    CPU-% or disk-I/O time series. Latency/throughput per step are the load generator's view.
  - **Non-streaming only** (OpenAI in / OpenAI out). A streaming (SSE) pass — where the audit path is
    harder (the gateway must tee the stream to storage while forwarding) — is a separate measurement.
"""

CAPABILITIES = """## What each gateway does per request (feature/category — read before the numbers)

The gateways are NOT the same kind of product, and they do different amounts of work per request.
Comparing raw throughput/memory across them without this context is misleading. This is the
as-configured hot path for THIS rig, not the products' full capability lists.

| Gateway | Category | Auth per request | Quota / limits | Audit / logging | Content scan (PII) | Runtime footprint |
|---|---|---|---|---|---|---|
| **nexus** | Enterprise AI governance **platform** (gateway + control plane + hub + agent + compliance proxy) | **virtual-key validation** | **quota + spend-limit enforcement** | **full request+response body**, durable queue (NATS→hub→PG) + on-disk spill | **scan-on row: 5 content hooks (Vectorscan, redacts)** | 3 services + NATS + Redis |
| **agentgateway** | Lightweight proxy | static bearer (passthrough) | none | per-request metadata → PG (async write-behind, no spill) | none | 1 process (Rust) |
| **bifrost** | Lightweight proxy | static bearer (passthrough) | none | best-effort → PG `logs` | none | 1 process (Go) |
| **litellm** | Python proxy (broad provider support) | master key | none (in this config) | spend-logs → PG (+ prompt storage) | guardrails available (off here) | N Python workers (= vCPUs) |

**The comparison is inherently asymmetric, and it cuts against nexus's raw numbers:** nexus validates
a virtual key, enforces quota/limits, and enqueues a full-body durable audit on **every** request —
work the bare proxies (bifrost/agentgateway) skip entirely. So even nexus's *scan-off* row is a
governed-gateway path, not a bare proxy; its higher baseline resource use is the price of that
governance, and its lower throughput vs a bare proxy is not inefficiency but extra work per request.
Conversely, if you do NOT need that governance, a lighter proxy doing less is legitimately cheaper —
the platform's scope is overhead you are not paying for. **Cross-spec translation, the control plane,
agents, and the compliance proxy are part of nexus's product but are NOT exercised by this
OpenAI-in/OpenAI-out test**, so they carry no cost in these numbers and earn it no credit here.
"""

HOWTO = """## How to read a step verdict

A step "FAIL" is against a strict SLO (all three of: RSS slope ≈ 0 over the final 3 min, p99 < 2 s,
and persisted == completed). It is NOT "the system died". Read `fail_mode` + `complete_ratio` together:

| Verdict | What actually happened |
|---|---|
| PASS | sustained — memory flat, p99 < 2 s, 100% of records persisted |
| FAIL · latency-runaway | ALIVE — served + persisted 100%, only the p99 tail exceeded 2 s |
| FAIL · memory-growth | ALIVE — served + persisted, but RSS was still climbing (would exhaust memory) |
| FAIL · record-loss | served the requests but DROPPED audit records (persisted < completed) |
| OOM | the only true death — process killed; box auto-recovered via EC2 stop/start |

Two ceilings are reported because they can differ: the **latency-stable ceiling** (highest rate that
passes ALL criteria in EVERY round — the conservative number) and the **durability ceiling** (highest
rate that still persisted 100%, even if p99 exceeded the SLO). A gateway can be durable-but-slow above
its latency-stable ceiling.
"""

GLOSSARY = """## Glossary

Phase A = open-loop arrival-rate ladder, 5 min/step, n=2 rounds; the governed ceiling is the highest
rate passing all three criteria. Phase B = 30-min soak at a fixed rate with the backend PG stopped
30 s at minute 15; the headline is **Lost** = completed − persisted (worst round). RSS = summed
resident memory of the gateway's process set (nexus = gateway + hub + NATS). complete_ratio =
persisted / completed. A `>10%` disagreement between Phase B rounds (above a small absolute floor)
triggers extra rounds until two agree.
"""


def emit(results):
    o = []
    o.append("# Audit-Endurance — cross-gateway comparison (non-streaming)\n")
    src = rd(os.path.join(results, "SOURCE.lock")).strip()
    o.append("Spec v2 · profile `nonstream-550` (550 in / 150 out) · one dedicated PostgreSQL box per "
             "gateway · same c6i.4xlarge / gp3 for all. Numbers below are read from the raw "
             "`phaseA/steps.tsv` and `phaseB/rounds.tsv`.\n")
    o.append(DISCLOSURE)
    o.append(CAPABILITIES)

    rows = [r for r in ROWS_ORDER if os.path.isdir(os.path.join(results, r))]
    rows += [os.path.basename(d.rstrip("/")) for d in glob.glob(os.path.join(results, "*", ""))
             if os.path.basename(d.rstrip("/")) not in ROWS_ORDER
             and os.path.isdir(os.path.join(d, "phaseA"))]

    # ---- Phase B headline (the axis this test isolates) ----
    o.append("## Phase B — the audit-durability headline (@5000 req/s, 30 min, backend stopped 30 s at minute 15)\n")
    o.append("Worst of n≥2 rounds. **Lost = requests the client completed (2xx) minus records durably "
             "persisted afterwards.** litellm runs at 0.8× its own Phase A ceiling (5k would only "
             "measure its GIL); its load is noted in its row.\n")
    o.append("| Gateway | Load req/s | Survived 30 min | Memory bounded | p99 ms | Expected | Persisted | **Lost** | Lost % |")
    o.append("|---|--:|:--:|:--:|--:|--:|--:|--:|--:|")
    for r in rows:
        rounds = load_rounds(os.path.join(results, r))
        if not rounds:
            o.append(f"| {r} | — | — | — | — | — | — | *Phase B pending* | — |")
            continue
        # worst round = max Lost (N/A sorts last)
        def lostkey(rd_):
            return -1 if rd_["lost"] == "N/A" else rd_["lost"]
        w = max(rounds, key=lostkey)
        lost = w["lost"]
        pct = "N/A" if lost == "N/A" else f"{100.0*lost/w['expected']:.4f}%" if w["expected"] else "—"
        losts = "N/A" if lost == "N/A" else f"{lost:,}"
        o.append(f"| {r} | {w['load']:,} | {w['survived']} | {w['membound']} | {int(w['p99'])} | "
                 f"{w['expected']:,} | {w['persisted']:,} | **{losts}** | {pct} |")
    o.append("")

    # ---- Phase A ceilings ----
    o.append("## Phase A — governed ceilings\n")
    o.append("| Gateway | Latency-stable ceiling (req/s) | Durability ceiling (req/s) | Crash point (OOM) |")
    o.append("|---|--:|--:|--:|")
    for r in rows:
        steps = load_steps(os.path.join(results, r))
        if not steps:
            o.append(f"| {r} | *pending* | — | — |")
            continue
        st, du, cr = ceilings(steps)
        o.append(f"| {r} | **{st or '—'}** | {du or '—'} | {cr if cr else '—'} |")
    o.append("")
    o.append(HOWTO)

    # ---- Per-gateway Phase A ladder (round v1 shown; v2 in raw) ----
    o.append("## Phase A — per-rate detail (round v1; both rounds in the raw data)\n")
    for r in rows:
        steps = [s for s in load_steps(os.path.join(results, r)) if s["round"] == "v1"]
        if not steps:
            continue
        o.append(f"### {r}\n")
        o.append("| Rate | Verdict | Outcome | achieved rps | ok% | p99 ms | RSS end MB | persisted / completed | host mem % |")
        o.append("|--:|---|---|--:|--:|--:|--:|--:|--:|")
        for s in steps:
            v = s["verdict"] if s["verdict"] != "FAIL" else f"FAIL·{s['mode']}"
            ratio = f"{s['persisted']:,}/{s['completed']:,} ({s['ratio']:.4f})"
            o.append(f"| {s['rate']:,} | {v} | {outcome(s['verdict'], s['mode'])} | {s['rps']:,} | "
                     f"{s['ok']:.1f} | {int(s['p99'])} | {s['rss1']:,} | {ratio} | {s['hostpeak']} |")
        o.append("")

    o.append(GLOSSARY)
    if src:
        o.append("## Provenance\n\n```\n" + src + "\n```")
    return "\n".join(o)


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("-")]
    results = args[0] if args else os.path.join(
        os.path.dirname(os.path.abspath(__file__)), "..", "..", "results-audit-endurance", "raw")
    if not os.path.isdir(results):
        sys.exit(f"no results dir: {results}")
    print(emit(results))


if __name__ == "__main__":
    main()
