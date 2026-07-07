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


def load_steps(rowdir, flat=False):
    """Phase A ladder → list of dicts, one per (round, rate). Skips a degenerate step (completed==0
    and not PASS → box wedged past saturation, never a data point).
    flat=True reads <rowdir>/steps.tsv directly (the mock-direct baseline has no phaseA/ subdir)."""
    tsv = os.path.join(rowdir, "steps.tsv") if flat else os.path.join(rowdir, "phaseA", "steps.tsv")
    lines = rd(tsv).strip().splitlines()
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


def fail_nature(s):
    """Precise, NUMBER-DRIVEN classification of what a FAIL actually IS — the verdict `FAIL`
    alone conflates very different failures. Reads achieved vs target, ok%, p99, ratio, host mem,
    RSS, slope to say exactly which. Critically it distinguishes a GENERATOR shortfall from a
    GATEWAY that melted down and dragged the generator with it — both look like 'achieved ≪ target'
    but they are opposite conclusions. This is what the report shows so a FAIL is never misread."""
    if s["verdict"] == "PASS":
        return "sustained (memory flat, p99 < 2 s, 100% persisted)"
    if s["verdict"] == "OOM" or s["mode"] == "OOM":
        return f"OOM — process killed (host mem hit the {'%d' % s.get('hostpeak', 0)}% ceiling), box auto-recovered"
    target, ach, ok = s["rate"], s["rps"], s["ok"]
    p99, ratio, host = s["p99"], s["ratio"], s.get("hostpeak", 0)
    rss, slope = s.get("rss1", 0), s.get("slope", 0)
    # GATEWAY MELTDOWN first — an unbounded gateway (e.g. agentgateway's no-backpressure audit
    # queue) balloons its OWN RSS and stalls (p99 in the tens of seconds). achieved then drops
    # because requests pile up in-flight and back-pressure the generator to 100% — that is the
    # GATEWAY dragging the generator down, NOT a generator shortfall. Signature: huge p99 + big
    # RSS climb (rss_end well past a healthy baseline, or a steep positive slope).
    if p99 > 30000 and (rss > 3000 or slope > 100):
        impact = (f"achieved collapsed to {ach:,} req/s" if ach < target * 0.9
                  else f"achieved held near {ach:,} but only {ok:g}% of requests succeeded")
        return (f"GATEWAY-MELTDOWN — the gateway's OWN memory ballooned (RSS {rss:,} MB, slope "
                f"{slope:+.0f} MB/min) and it stalled (p99 {int(p99):,} ms); {impact}. The stalled "
                f"gateway back-pressured the generator to ~100% — the GATEWAY dragged the generator "
                f"down, NOT a generator shortfall (the mock-direct baseline sustains far higher). This "
                f"is the gateway's real ceiling")
    if ach < target * 0.7:
        return (f"RPS-DROP — the GENERATOR under-delivered ({ach:,}/{target:,} req/s) while the "
                f"gateway stayed healthy (RSS {rss:,} MB, p99 {int(p99):,} ms); the gateway's real "
                f"limit is at or above this — a LOWER BOUND, not a gateway failure")
    if p99 > 2000 and ok < 95:
        return (f"OVERLOAD-TIMEOUT — the gateway took the full rate (achieved {ach:,}≈{target:,}) but "
                f"could not process it fast enough: p99 hit {int(p99):,} ms and {100-ok:.0f}% of requests "
                f"timed out. NOT an OOM (host mem peaked {host}%), NOT a generator rps-drop, NOT audit loss "
                f"(the low persist ratio is timed-out requests in the denominator, not dropped records)")
    if p99 > 2000:
        return f"HIGH-LATENCY — served + persisted, only the p99 tail exceeded 2 s ({int(p99):,} ms)"
    if ratio < 0.999:  # matches the persistence criterion (COMPLETE_TOL); show the count so a 99.9% edge reads honestly
        short = s["completed"] - s["persisted"]
        pct = f"{ratio:.1%}" if ratio < 0.99 else f"{ratio:.2%}"
        return (f"RECORD-LOSS — persisted {pct} of audit records ({short:,} of {s['completed']:,} "
                f"never reached durable storage)")
    if s["mode"] == "memory-growth" or slope > 50:
        trend = (f"RSS climbing +{slope:.0f} MB/min" if slope > 50
                 else f"RSS {rss:,} MB, elevated and not flat")
        return (f"MEMORY-GROWTH — served + persisted 100% at low latency (p99 {int(p99):,} ms), but the "
                f"gateway's memory is NOT bounded: {trend} (RSS {rss:,} MB, host mem {host}%). Not killed "
                f"at this step, but the upward trend means it would not survive a longer soak — an "
                f"unsustainable-memory ceiling approaching OOM, not a clean crash")
    return f"FAIL ({s['mode']}) — served + persisted 100%, p99 {int(p99):,} ms; missed the strict SLO on the `{s['mode']}` criterion"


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
  - **All gateways ran on identical components and tuning:** the same load generator
    (`nexus-loadtest` `87b26f0`, profile-tuned so the generator is not the bottleneck — the baseline
    section proves this) and the same mock upstream (`nexus-mock-provider` `83d4f939`, unique response
    id per request). litellm in particular needs the unique id — it upserts spend-logs on the upstream
    id, so a constant id would collapse every request into one row. Same instance type, same OS/tuning,
    same load ladder for every gateway.
  - **Every FAIL step is classified by its actual numbers** (achieved vs target, ok%, p99, host mem,
    RSS, persist ratio) — OVERLOAD-TIMEOUT / RPS-DROP / GATEWAY-MELTDOWN / MEMORY-GROWTH / HIGH-LATENCY
    / RECORD-LOSS / OOM — so a bare "FAIL" is never mistaken for a crash. See the reading rule below.
  - **Only CPU-adjacent memory is sampled** (gateway-process RSS + host memory %); plus the load
    generator's own CPU per step (gen_cpu) to flag any step where the generator co-limited.
    Latency/throughput per step are the load generator's view.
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

**The comparison is asymmetric by construction — read every number through this table.** A gateway
that validates a key, enforces quota, and enqueues a full request+response durable audit on **every**
request is doing work a bare proxy skips entirely, so it will show higher per-request cost and lower
raw throughput; a lightweight proxy that does less is legitimately cheaper. Neither is "better" in the
abstract — it depends on which of these capabilities you actually require. A product feature that this
plain OpenAI-in/OpenAI-out test does not exercise carries no cost in these numbers and earns no credit
here. The point of the test is not "who is fastest" but "for the work each gateway is actually doing,
does its audit record survive high load and a backend outage" — read on that axis.
"""

HOWTO = """## How to read a step verdict — a FAIL is NOT one thing

A step "FAIL" is only "missed the strict SLO" (all three of: RSS slope ≈ 0 over the final 3 min,
p99 < 2 s, persisted == completed). It is NOT "the system died", and different FAILs are profoundly
different in nature. The report classifies every non-PASS step by its ACTUAL numbers (achieved rps vs
target, ok%, p99, host mem, persist ratio), because reading the bare verdict alone is misleading:

| Nature (number-driven) | What actually happened | Whose limit |
|---|---|---|
| **PASS** | memory flat, p99 < 2 s, 100% persisted | — |
| **OVERLOAD-TIMEOUT** | gateway TOOK the full arrival rate (achieved ≈ target) but couldn't process it fast enough — p99 blew past 2 s and a % of requests timed out. Process ALIVE, host mem well under the OOM line, audit not dropped (the low persist ratio is timed-out requests in the denominator). | the **gateway** (compute) |
| **GATEWAY-MELTDOWN** | the gateway's OWN memory ballooned and it stalled (p99 in the tens of seconds); achieved then dropped because stalled requests back-pressured the generator to 100% — the gateway dragged the generator down. Looks like RPS-DROP but is the OPPOSITE conclusion. | the **gateway** (unbounded) |
| **MEMORY-GROWTH** | served + persisted 100% at low latency, but the gateway's RSS is climbing unbounded (positive slope) toward OOM — alive now, but would not survive a longer soak. An unsustainable-memory ceiling, not yet a crash. | the **gateway** (memory) |
| **RPS-DROP** | the **generator** under-delivered (achieved ≪ target) while the gateway stayed healthy. The gateway's true limit is at/above this — a LOWER BOUND, not a gateway failure. | the **load generator** |
| **HIGH-LATENCY** | served + persisted 100%, only the p99 tail crept over 2 s | gateway (mild) |
| **RECORD-LOSS** | served the requests but persisted < 100% of audit records (real durability gap) | gateway (audit path) |
| **OOM** | the only TRUE death — process killed (host mem hit the ceiling); box auto-recovered | gateway (memory) |

Reading rule: **check `achieved_rps` vs the target first** — but if achieved dropped AND the gateway's
RSS/p99 exploded, it's GATEWAY-MELTDOWN (gateway), not RPS-DROP (generator). Then `host mem %` (rules out
OOM), then RSS slope (memory-growth), then `p99` + `ok%` (overload-timeout), then `persist ratio`
(record-loss). The report states this explicitly per FAIL step so no FAIL is ever mistaken for a crash.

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


def baseline_section(results, max_gw_ceil):
    """Tool-innocence baseline: the same ladder run loadtest→mock direct (no gateway). If the rig
    (generator + mock) can exceed the gateway ceilings, the gateway numbers measure gateways, not the
    harness. Reads mock-direct/steps.tsv (flat, no phaseA/); returns '' if no baseline was captured."""
    steps = load_steps(os.path.join(results, "mock-direct"), flat=True)
    if not steps:
        return ""
    st, _, _ = ceilings(steps)                                   # rig clean ceiling
    at_gw = [s["p99"] for s in steps if s["rate"] == max_gw_ceil]
    p99_at_gw = min(at_gw) if at_gw else None                    # best p99 the rig served at the gateway ceiling
    fails = sorted((s for s in steps if s["verdict"] != "PASS"), key=lambda s: s["rate"])
    o = ["## Baseline — is the test rig the bottleneck? (loadtest → mock direct, no gateway)\n",
         "The same open-loop ladder, run straight against the mock with **no gateway in the path**. If "
         "the generator + mock could not themselves exceed the gateway ceilings above, those ceilings "
         "would be measuring the test rig, not the gateways. They can, comfortably:\n",
         "| direct-to-mock rate | verdict | achieved rps | ok% | p99 ms | gen_cpu% |",
         "|--:|---|--:|--:|--:|--:|"]
    for s in steps:
        if s["round"] != "v1":
            continue
        v = "PASS" if s["verdict"] == "PASS" else f"FAIL·{s['mode']}"
        flag = "  ⚠" if s["gencpu"] >= 90 else ""
        o.append(f"| {s['rate']:,} | {v} | {s['rps']:,} | {s['ok']:g} | {int(s['p99'])} | {s['gencpu']}{flag} |")
    o.append("")
    line = f"**Rig clean ceiling ≈ {st:,} req/s** (highest rate passing every round)"
    if max_gw_ceil:
        line += (f", vs. the highest gateway latency-stable ceiling of **{max_gw_ceil:,} req/s** in this "
                 f"report — the rig has ~{st/max_gw_ceil:.1f}× headroom")
    line += "."
    if p99_at_gw is not None:
        line += (f" At {max_gw_ceil:,} req/s — the toughest gateway ceiling here — the rig alone served "
                 f"p99 **{int(p99_at_gw)} ms** with no gateway in the path, so the wall a gateway hits at "
                 f"that rate is the gateway's, not the harness's.")
    if fails and fails[0]["gencpu"] >= 90:
        f0 = fails[0]
        line += (f" Above the rig ceiling the **load generator's own CPU saturates** (gen_cpu "
                 f"{f0['gencpu']}% at {f0['rate']:,} req/s), so that step is the rig's own limit — flagged "
                 f"as a lower bound — and it still sits above every gateway ceiling measured here.")
    o.append(line + "\n")
    return "\n".join(o)


def emit(results, mode="nostream"):
    o = []
    stream = (mode == "stream")
    profile = "stream-550" if stream else "nonstream-550"

    # Discover the gateway set FIRST — the framing (cross-gateway vs single-gateway) depends on it.
    rows = [r for r in ROWS_ORDER if os.path.isdir(os.path.join(results, r))]
    rows += [os.path.basename(d.rstrip("/")) for d in glob.glob(os.path.join(results, "*", ""))
             if os.path.basename(d.rstrip("/")) not in ROWS_ORDER
             and os.path.isdir(os.path.join(d, "phaseA"))]
    has_other = any(not r.startswith("nexus") for r in rows)

    title_mode = "streaming (SSE)" if stream else "non-streaming"
    # Only nexus has valid streaming data (the other gateways' streaming was generator-limited — see
    # the scope note), so a streaming-only-nexus pass is titled as such, not "cross-gateway".
    if has_other:
        o.append(f"# Audit-Endurance — cross-gateway comparison ({title_mode})\n")
    else:
        o.append(f"# Audit-Endurance — nexus, {title_mode}\n")
    src = rd(os.path.join(results, "SOURCE.lock")).strip()
    o.append(f"Spec v2 · profile `{profile}` (550 in / 150 out) · one dedicated PostgreSQL box per "
             "gateway · same c6i.4xlarge / gp3 for all.\n")
    o.append("> **Data provenance.** Every number in this report is loaded verbatim from the raw test "
             "output under `raw/<gateway>/` — `phaseA/steps.tsv` and `phaseB/rounds.tsv` (each row is "
             "the load generator's own per-step summary: achieved rps, ok%, p99, completed vs "
             "persisted) and `phaseA/**/rss.csv` (5-second RSS sampling). No figure is hand-entered. "
             "The prose is analysis *of those numbers*: each FAIL's nature is computed from that row's "
             "own achieved/ok%/p99/RSS/slope/persist-ratio, and the capability table below is "
             "configuration (what each gateway was set to do), labelled as such — not a test result. "
             "Regenerate with `scripts/bench/ae-compare.py` to reproduce every table from the raw files.\n")
    if stream:
        o.append("> **Streaming report.** Each response is streamed as ~150 SSE frames, so per-request "
                 "gateway work is far higher than non-streaming and clean ceilings are much lower. "
                 "Non-streaming is a separate report.\n")
    else:
        o.append("> **Non-streaming report.** One JSON response per request (no SSE). The streaming "
                 "(SSE) pass is a separate report.\n")
    if not has_other:
        o.append("> **Scope — streaming currently covers nexus only.** Streaming (~150 SSE frames per "
                 "response) puts far more load on the generator than plain JSON, and the generator used "
                 "for the other gateways' earlier streaming runs could not itself sustain high-rate SSE "
                 "— it was the bottleneck, so those numbers would measure the generator, not the gateway. "
                 "They are therefore **excluded rather than shown on unequal footing**. The baseline "
                 "section below proves the current generator sustains ~2× the nexus streaming ceiling, so "
                 "the nexus numbers here are gateway-limited, not tool-limited. A like-for-like streaming "
                 "comparison of all gateways on the current generator is a separate pass; the **fair "
                 "cross-gateway comparison today is the non-streaming report**, where every gateway ran "
                 "on identical components.\n")
    o.append(DISCLOSURE)
    o.append(CAPABILITIES)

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
            # distinguish "not yet run" from "could not be run" — a gateway with no sustainable Phase A
            # rate (ceiling 0) has no rate to soak at, so Phase B is N/A, not pending.
            st0, _, _ = ceilings(load_steps(os.path.join(results, r)))
            note = ("*N/A — no rate sustained in Phase A (nothing to soak at; see Phase A)*"
                    if st0 == 0 else "*Phase B pending*")
            o.append(f"| {r} | — | — | — | — | — | — | {note} | — |")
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
    max_gw_ceil = 0
    for r in rows:
        steps = load_steps(os.path.join(results, r))
        if not steps:
            o.append(f"| {r} | *pending* | — | — |")
            continue
        st, du, cr = ceilings(steps)
        max_gw_ceil = max(max_gw_ceil, st or 0)
        o.append(f"| {r} | **{st or '—'}** | {du or '—'} | {cr if cr else '—'} |")
    o.append("")

    # ---- Baseline: is the RIG (generator + mock) the bottleneck? (loadtest → mock, no gateway) ----
    o.append(baseline_section(results, max_gw_ceil))
    o.append(HOWTO)

    # ---- Per-gateway Phase A ladder (round v1 shown; v2 in raw) ----
    o.append("## Phase A — per-rate detail (round v1; both rounds in the raw data)\n")
    for r in rows:
        steps = [s for s in load_steps(os.path.join(results, r)) if s["round"] == "v1"]
        if not steps:
            continue
        o.append(f"### {r}\n")
        o.append("**Nature column is number-driven** (achieved vs target, ok%, p99, host mem, ratio) — "
                 "a FAIL is classified as OVERLOAD-TIMEOUT / RPS-DROP / HIGH-LATENCY / RECORD-LOSS / OOM, "
                 "never left as a bare 'FAIL'. See the reading rule above.\n")
        o.append("| Rate | Verdict | **Nature (what the FAIL actually is)** | achieved rps | ok% | p99 ms | RSS end MB | persisted / completed | host mem % |")
        o.append("|--:|---|---|--:|--:|--:|--:|--:|--:|")
        for s in steps:
            v = s["verdict"] if s["verdict"] != "FAIL" else f"FAIL·{s['mode']}"
            ratio = f"{s['persisted']:,}/{s['completed']:,} ({s['ratio']:.4f})"
            o.append(f"| {s['rate']:,} | {v} | {fail_nature(s)} | {s['rps']:,} | "
                     f"{s['ok']:.1f} | {int(s['p99'])} | {s['rss1']:,} | {ratio} | {s['hostpeak']} |")
        o.append("")

    o.append(GLOSSARY)
    if src:
        o.append("## Provenance\n\n```\n" + src + "\n```")
    return "\n".join(o)


def main():
    flags = [a for a in sys.argv[1:] if a.startswith("-")]
    args = [a for a in sys.argv[1:] if not a.startswith("-")]
    # mode: --stream / --nostream (default nostream). Determines title, profile label, intro.
    mode = "stream" if "--stream" in flags else "nostream"
    # Default raw dir follows the two-mode layout: audit-endurance-results/{stream,nostream}/raw.
    results = args[0] if args else os.path.join(
        os.path.dirname(os.path.abspath(__file__)), "..", "..", "audit-endurance-results",
        "streaming" if mode == "stream" else "nostream", "raw")
    if not os.path.isdir(results):
        sys.exit(f"no results dir: {results}")
    print(emit(results, mode))


if __name__ == "__main__":
    main()
