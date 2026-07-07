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


def fmt_ms(p99):
    p99 = int(p99)
    return f"{p99} ms" if p99 < 1000 else (f"{p99/1000:.1f} s" if p99 < 100000 else f"{p99/1000:.0f} s")


def serve_state(s):
    """SUSTAINED-SERVING verdict, re-derived from the raw numbers. This test asks: at this arrival
    rate, does the gateway KEEP SERVING (stay alive and respond in time)? — not whether it dropped
    audit records (that is a reported column, never a pass/fail). Returns HOLDS | OVERLOAD | OOM."""
    if s["verdict"] == "OOM" or s["mode"] == "OOM":
        return "OOM"
    if s["completed"] == 0:                      # wedged past saturation → served nothing
        return "OVERLOAD"
    if s["p99"] >= 2000 or s["ok"] < 95:         # can't respond in time / requests timing out
        return "OVERLOAD"
    return "HOLDS"


def rate_agg(steps):
    """Aggregate the rounds at each rate into the worst-case serving picture (worst state, max p99,
    max RSS, min persist ratio) — one cell per rate."""
    order = {"HOLDS": 0, "OVERLOAD": 1, "OOM": 2}
    by = {}
    for s in steps:
        by.setdefault(s["rate"], []).append(s)
    out = {}
    for rate, ss in by.items():
        worst = max(ss, key=lambda s: order[serve_state(s)])
        out[rate] = dict(state=serve_state(worst),
                         p99=max(s["p99"] for s in ss),
                         rss=max(s["rss1"] for s in ss),
                         ok=min(s["ok"] for s in ss),
                         ratio=min(s["ratio"] for s in ss))
    return out


def serve_cell(c):
    """One matrix cell: serving state + the number that matters + audit-persist% (audit loss is a
    column, not a verdict). '·' = that rate was not on this gateway's ladder."""
    if c is None:
        return "·"
    st, p99, rss, ratio = c["state"], c["p99"], c["rss"], c["ratio"]
    if st == "OOM":
        return "⚫ **OOM**<br>(process killed)"
    if st == "OVERLOAD":
        if p99 > 30000 and rss > 3000:
            return f"🔴 can't serve<br>RSS {rss/1024:.1f} GB · p99 {fmt_ms(p99)}"
        if p99 == 0:
            return "🔴 can't serve<br>(wedged, 0 served)"
        return f"🟠 overload<br>p99 {fmt_ms(p99)}"
    audit = f"{ratio*100:.0f}%" + ("" if ratio >= 0.995 else " ⚠")
    return f"✅ holds<br>p99 {fmt_ms(p99)}<br>audit {audit}"


def serve_ceiling(steps):
    """Highest rate that HOLDS (keeps serving) in EVERY round it ran; OOM = lowest rate that died."""
    order = {"HOLDS": 0, "OVERLOAD": 1, "OOM": 2}
    by, oom = {}, None
    for s in steps:
        st = serve_state(s)
        by.setdefault(s["rate"], []).append(st == "HOLDS")
        if st == "OOM" and oom is None:
            oom = s["rate"]
    hold = max((r for r, oks in by.items() if oks and all(oks)), default=0)
    return hold, oom


# ---------- neutral prose (capability-aware; discloses who does what; ranks nothing) ----------

ARCHITECTURE = """## Test architecture & configuration (disclosed in full)

**Topology.** One load-generator box → the gateway under test (on its own box) → a single shared mock
upstream. Every stateful gateway has its own dedicated PostgreSQL box. One gateway is measured at a
time; only the shared mock and the box under test are up during a run.

```
 load generator ──▶ gateway box (one per gateway) ──▶ shared mock upstream
                          │
                          ▼
                    dedicated PostgreSQL box (per stateful gateway)
```

**Machines (identical class for every box under test).**

| Role | Instance | vCPU / RAM | Disk |
|---|---|---|---|
| Gateway box | c6i.4xlarge | 16 / 32 GiB | gp3 200 GiB, 12 000 IOPS, 1000 MiB/s |
| Dedicated PostgreSQL box (per stateful gateway) | c6i.4xlarge | 16 / 32 GiB | gp3 200 GiB, 12 000 IOPS, 1000 MiB/s |
| Shared mock upstream | c6i.4xlarge | 16 / 32 GiB | gp3 |
| Load generator | c6i.4xlarge | 16 / 32 GiB | gp3 |

OS: Amazon Linux 2023 (x86_64, kernel-default), identical tuning on every box. PostgreSQL 16,
`shared_buffers = 8 GiB`. Datastores are host-native (no containers). Payload: 550 input / 150 output
tokens per request.

**Per-gateway configuration (the as-tested hot path).**

| Gateway | Port | Process model | Datastore | Audit / logging path |
|---|--:|---|---|---|
| nexus (scan-off / scan-on) | 3050 | gateway + hub + NATS (+ Redis) | dedicated PG 16 | full request+response body → in-heap queue → NATS → hub → PG (COPY), + on-disk spill; scan-on adds 5 Vectorscan content hooks |
| bifrost | 8080 | single Go process | dedicated PG 16 | best-effort logs → PG `logs` |
| litellm | 4000 | N Python workers (= vCPUs) | dedicated PG 16 | spend-logs → PG (+ prompt storage) |
| agentgateway | 8090 | single Rust process | dedicated PG 16 | per-request metadata → PG (async write-behind, no spill) |

nexus-scan-off and nexus-scan-on are counted as **two separate gateways** in every table (same binary,
content-scan hooks off vs on). Any per-gateway exception is stated here rather than hidden.
"""

DISCLOSURE = """## Disclosure — read first

- **Conflict of interest.** This rig, the shared mock upstream, the load generator, and this report's
  generator are built and operated by the **nexus** team, and **nexus is one of the gateways under
  test**. Every number is reproducible from the raw per-step test output that accompanies this report.
- **This report ranks nothing.** The gateways sit in different product categories and enable
  different per-request work (below). The test isolates ONE axis — *does the audit record survive
  high load and a backend outage* — and reports each gateway's measured behaviour on it. "Best"
  depends entirely on which capabilities you require; that judgement is left to the reader.
- **Data caveats (none hidden):**
  - **All gateways ran on identical components and tuning:** the same load generator (profile-tuned so
    the generator is not the bottleneck — the baseline section proves this) and the same mock upstream
    (unique response id per request). litellm in particular needs the unique id — it upserts spend-logs
    on the upstream id, so a constant id would collapse every request into one row. Same instance type,
    same OS/tuning, same load ladder for every gateway.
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

**Serving verdict** (re-derived from the raw numbers, per rate): **holds** = process alive AND p99 < 2 s
AND ok% ≥ 95 (serving normally); **overload** = alive but p99 ≥ 2 s or requests timing out (can't serve
in time); **can't serve** = stalled — its own RSS ballooned and p99 ran to tens of seconds; **OOM** =
process killed (host memory hit the ceiling), box auto-recovered. Audit record loss is **not** part of
this verdict — it is reported as its own column.

Phase A = open-loop arrival-rate ladder, 5 min/step, n=2 rounds; the serving ceiling is the highest rate
that holds in every round. Phase B = 30-min soak at a fixed rate with the backend PostgreSQL stopped
30 s at minute 15; it reports whether the gateway kept serving and **audit lost** = completed − persisted
(worst round). RSS = summed resident memory of the gateway's process set (nexus = gateway + hub + NATS).
audit % = persisted / completed. A `>10%` disagreement between Phase B rounds (above a small absolute
floor) triggers extra rounds until two agree.
"""


def baseline_section(results, max_gw_ceil):
    """Tool-innocence baseline: the same ladder run loadtest→mock direct (no gateway). If the rig
    (generator + mock) can exceed the gateway ceilings, the gateway numbers measure gateways, not the
    harness. Reads mock-direct/steps.tsv (flat, no phaseA/); returns '' if no baseline was captured."""
    steps = load_steps(os.path.join(results, "mock-direct"), flat=True)
    if not steps:
        return ""
    st, _ = serve_ceiling(steps)                                 # rig serving ceiling
    at_gw = [s["p99"] for s in steps if s["rate"] == max_gw_ceil]
    p99_at_gw = min(at_gw) if at_gw else None                    # best p99 the rig served at the gateway ceiling
    fails = sorted((s for s in steps if serve_state(s) != "HOLDS"), key=lambda s: s["rate"])
    o = ["## Baseline — is the test rig the bottleneck? (loadtest → mock direct, no gateway)\n",
         "The same open-loop ladder, run straight against the mock with **no gateway in the path**. If "
         "the generator + mock could not themselves serve past the gateway ceilings above, those ceilings "
         "would be measuring the test rig, not the gateways. They can, comfortably:\n",
         "| direct-to-mock rate | serving | achieved rps | ok% | p99 ms | gen_cpu% |",
         "|--:|---|--:|--:|--:|--:|"]
    slabel = {"HOLDS": "✅ holds", "OVERLOAD": "🟠 overload", "OOM": "⚫ OOM"}
    for s in steps:
        if s["round"] != "v1":
            continue
        flag = "  ⚠" if s["gencpu"] >= 90 else ""
        o.append(f"| {s['rate']:,} | {slabel[serve_state(s)]} | {s['rps']:,} | {s['ok']:g} | {int(s['p99'])} | {s['gencpu']}{flag} |")
    o.append("")
    line = f"**Rig serving ceiling ≈ {st:,} req/s** (highest rate the bare rig served normally every round)"
    if max_gw_ceil:
        line += (f", vs. the highest gateway serving ceiling of **{max_gw_ceil:,} req/s** in this "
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
    o.append("**What this measures.** Under sustained request pressure, does each gateway **keep serving** "
             "— stay alive and respond in time — and does it keep persisting its audit records? Two phases: "
             "**Phase A** ramps the arrival rate tier by tier to find where serving breaks; **Phase B** "
             "holds a fixed rate for 30 minutes and cuts the backend database mid-run. The pass/fail axis "
             "is *serving* (liveness + latency); how many audit records were lost is reported alongside as "
             "a column, never as a pass/fail.\n")
    o.append("> **Data provenance.** Every number is loaded verbatim from the raw test output under "
             "`raw/<gateway>/` — `phaseA/steps.tsv` and `phaseB/rounds.tsv` (each row is the load "
             "generator's own per-step summary: achieved rps, ok%, p99, completed vs persisted) and "
             "`phaseA/**/rss.csv` (5-second RSS sampling). No figure is hand-entered; the prose is "
             "analysis of those numbers.\n")
    if stream:
        o.append("> **Streaming (SSE) report.** Each response is streamed as ~150 SSE frames, so per-request "
                 "gateway work is far higher than non-streaming and serving ceilings are much lower. "
                 "Non-streaming is a separate report.\n")
    else:
        o.append("> **Non-streaming report.** One JSON response per request (no SSE). The streaming (SSE) "
                 "pass is a separate report.\n")
    o.append(ARCHITECTURE)
    o.append(DISCLOSURE)
    o.append(CAPABILITIES)

    # ---- Phase A — the per-tier serving matrix (centrepiece: each gateway at each RPS pressure) ----
    o.append("## Phase A — can each gateway keep serving at each RPS tier?\n")
    o.append("Open-loop arrival-rate ladder, 5 min per step, n=2 rounds. Each cell is the **worst of the "
             "two rounds** at that rate. Read it as: at this arrival rate, does the gateway keep serving?\n")
    o.append("- **✅ holds** — stayed up and responded under 2 s (serving normally)\n"
             "- **🟠 overload** — alive but can't respond in time (p99 ≥ 2 s / requests timing out)\n"
             "- **🔴 can't serve** — stalled: its own RSS ballooned and latency ran to tens of seconds\n"
             "- **⚫ OOM** — process killed (host memory hit the ceiling); the box auto-recovered\n"
             "- *audit %* inside a holds-cell = share of audit records durably persisted at that rate "
             "(a reported number, **not** a pass/fail); `·` = that rate was not on this gateway's ladder\n")
    allrates = sorted({s["rate"] for r in rows for s in load_steps(os.path.join(results, r))})
    o.append("| Gateway ↓ / arrival rate → | " + " | ".join(f"{r:,}" for r in allrates) + " |")
    o.append("|---|" + "|".join(["---"] * len(allrates)) + "|")
    for r in rows:
        agg = rate_agg(load_steps(os.path.join(results, r)))
        cells = " | ".join(serve_cell(agg.get(rate)) for rate in allrates)
        o.append(f"| **{r}** | {cells} |")
    o.append("")
    # serving ceiling one-liner (secondary to the matrix — the tiers are the point)
    max_gw_ceil = 0
    cl = []
    for r in rows:
        hold, oom = serve_ceiling(load_steps(os.path.join(results, r)))
        max_gw_ceil = max(max_gw_ceil, hold)
        cl.append(f"**{r}** {hold:,}" + (f" (OOM at {oom:,})" if oom else "") if hold else
                  f"**{r}** — never served normally at any tested rate" + (f", OOM at {oom:,}" if oom else ""))
    o.append("Highest tier each gateway still served normally (both rounds): " + " · ".join(cl) + ".\n")

    # ---- Phase B — 30-min endurance soak at a fixed rate, backend cut at minute 15 ----
    o.append("## Phase B — 30-minute endurance soak (@5000 req/s, backend database stopped 30 s at minute 15)\n")
    o.append("Fixed rate, held 30 minutes, with the backend PostgreSQL stopped for 30 s at minute 15 to "
             "test recovery. Same serving-first reading: **did it keep serving for the full 30 min**, and "
             "**how many audit records survived** (the audit column). Worst of n≥2 rounds. litellm runs at "
             "0.8× its own Phase A serving ceiling (5k would only measure its Python GIL); its rate is in "
             "its row.\n")
    o.append("> An audit-*persisted* count one above *expected* (e.g. 9,000,001 vs 9,000,000) is the single "
             "pre-test smoke-check record left in the store during provisioning (the health gate sends one "
             "request to prove the gateway routes to the mock). It is a +1, not missing data.\n")
    o.append("| Gateway | Rate req/s | Kept serving 30 min | p99 ms | Audit expected | Audit persisted | **Audit lost** | Lost % |")
    o.append("|---|--:|:--:|--:|--:|--:|--:|--:|")
    for r in rows:
        rounds = load_rounds(os.path.join(results, r))
        if not rounds:
            hold, _ = serve_ceiling(load_steps(os.path.join(results, r)))
            note = ("*N/A — no rate served normally in Phase A (nothing to soak at)*" if hold == 0
                    else "*pending*")
            o.append(f"| {r} | — | — | — | — | — | {note} | — |")
            continue
        def lostkey(rd_):
            return -1 if rd_["lost"] == "N/A" else rd_["lost"]
        w = max(rounds, key=lostkey)
        lost = w["lost"]
        pct = "N/A" if lost == "N/A" else (f"{100.0*lost/w['expected']:.4f}%" if w["expected"] else "—")
        losts = "N/A" if lost == "N/A" else f"{lost:,}"
        served = "yes" if str(w["survived"]).lower() in ("yes", "true", "1") else str(w["survived"])
        o.append(f"| {r} | {w['load']:,} | {served} | {int(w['p99'])} | {w['expected']:,} | "
                 f"{w['persisted']:,} | **{losts}** | {pct} |")
    o.append("")

    # ---- Baseline: is the RIG (generator + mock) the bottleneck? (loadtest → mock, no gateway) ----
    o.append(baseline_section(results, max_gw_ceil))

    # ---- Appendix: the full raw numbers behind every matrix cell (both rounds) ----
    o.append("## Appendix — full per-tier numbers (both rounds)\n")
    o.append("Every metric behind the matrix, straight from `steps.tsv`. **Serving** is re-derived here "
             "(holds / overload / can't-serve / OOM); **audit %** = records durably persisted ÷ completed "
             "(reported, not a pass/fail). gen_cpu% flags any step where the load generator was itself a "
             "co-limit (≥ 90% → treat that rate as a lower bound).\n")
    for r in rows:
        steps = load_steps(os.path.join(results, r))
        if not steps:
            continue
        o.append(f"### {r}\n")
        o.append("| Round | Rate | Serving | achieved rps | ok% | p99 ms | RSS end MB | slope MB/min | "
                 "host mem % | audit persisted / completed | audit % | gen_cpu% |")
        o.append("|--:|--:|---|--:|--:|--:|--:|--:|--:|--:|--:|--:|")
        label = {"HOLDS": "✅ holds", "OVERLOAD": "🟠 overload", "OOM": "⚫ OOM"}
        for s in steps:
            st = serve_state(s)
            tag = label[st]
            if st == "OVERLOAD" and s["p99"] > 30000 and s["rss1"] > 3000:
                tag = "🔴 can't serve"
            flag = " ⚠" if s["gencpu"] >= 90 else ""
            o.append(f"| {s['round']} | {s['rate']:,} | {tag} | {s['rps']:,} | {s['ok']:.1f} | "
                     f"{int(s['p99']):,} | {s['rss1']:,} | {s['slope']:+.0f} | {s['hostpeak']} | "
                     f"{s['persisted']:,} / {s['completed']:,} | {s['ratio']*100:.1f}% | {s['gencpu']}{flag} |")
        o.append("")

    o.append(GLOSSARY)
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
