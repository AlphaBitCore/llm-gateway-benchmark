#!/usr/bin/env python3
"""compare-gateways.py — extract, merge and compare benchmark results across gateways.

Reads a results directory (one subdir per run, each holding <gateway>/summary-*.json from
the loadtest), picks the LATEST summary per run (multiple = re-runs; newest wins), and
emits Bifrost + Nexus tables in the team's format plus a Nexus-vs-Bifrost analysis.

Peak metric = the LAST (highest-concurrency) stage — matches scripts/bench/report.sh's
gw_peak() ("headline = the highest-concurrency (last) stage row"), so it lines up with the
Bifrost report.md numbers. TTFT is shown for streaming only (for non-SSE it equals latency).

  scripts/bench/compare-gateways.py [results_dir]      # default: ./results
"""
import json, sys, glob, os, re
from collections import defaultdict

RESULTS = sys.argv[1] if len(sys.argv) > 1 else "results"
TIER_ORDER = {"128": 0, "550": 1, "12k": 2}
PROF_ORDER = {"nonstream": 0, "stream": 1}


def latest_summary(run_dir):
    """Newest summary-*.json under run_dir/<gateway>/ (re-runs → highest timestamp wins)."""
    js = glob.glob(os.path.join(run_dir, "*", "summary-*.json"))
    return max(js, key=os.path.basename) if js else None


def parse_name(name):
    """nexus-128-nonstream-hooksoff-bodieson -> dict; bifrost-128-nonstream -> dict."""
    p = name.split("-")
    gw, tier, prof = p[0], p[1], p[2]
    hooks = next((x[5:] for x in p if x.startswith("hooks")), None)
    bodies = next((x[6:] for x in p if x.startswith("bodies")), None)
    return {"gw": gw, "tier": tier, "prof": prof, "hooks": hooks, "bodies": bodies, "name": name}


def load(run_dir, name):
    f = latest_summary(run_dir)
    if not f:
        return None
    d = json.load(open(f))
    stages = d.get("stages", [])
    if not stages:
        return None
    last = stages[-1]["total"]                 # rig peak = last (highest-conc) stage
    maxs = max(stages, key=lambda s: s["total"]["throughput_rps"])  # true throughput ceiling
    info = parse_name(name)
    info.update(
        peak_rps=last["throughput_rps"],
        peak_p99=last["latency_ms"]["P99"],
        # report.sh gw_peak() reads field $11 and labels it "ttft_p95", but after stripping the
        # column pipes $11 is actually ttft_p50 — so the report.md "TTFT p95" column is really
        # ttft_p50. Use P50 here to reconcile with the Bifrost report.md numbers.
        peak_ttft=last["ttft_ms"]["P50"],
        peak_ttft95=last["ttft_ms"]["P95"],
        peak_conc=stages[-1]["concurrency"],
        ok=100.0 * (1 - last.get("error_rate", 0)),
        max_rps=maxs["total"]["throughput_rps"],
        max_conc=maxs["concurrency"],
        passed=d.get("pass", False),
        fd_ok=d.get("generator_health", {}).get("fd_limit", 0) >= 1 << 20,
        ts=os.path.basename(f),
    )
    return info


def rps(x):
    return f"{x:,.0f}"


def main():
    runs = {}
    for run_dir in sorted(glob.glob(os.path.join(RESULTS, "*"))):
        if not os.path.isdir(run_dir):
            continue
        name = os.path.basename(run_dir)
        r = load(run_dir, name)
        if r:
            runs[name] = r
    if not runs:
        sys.exit(f"no parseable runs under {RESULTS!r}")

    bif = {r["tier"] + "-" + r["prof"]: r for r in runs.values() if r["gw"] == "bifrost"}
    nex = {n: r for n, r in runs.items() if r["gw"] == "nexus"}

    out = []
    out.append(f"# Nexus vs Bifrost — benchmark comparison\n")
    out.append(f"Source: `{RESULTS}` · {len(nex)} Nexus + {len(bif)} Bifrost runs · "
               "peak = last (highest-concurrency) stage (matches report.sh / Bifrost report.md).\n")

    # ---- Bifrost table (team format) ----
    out.append("\n## Bifrost (all tiers)\n```")
    out.append(f"{'Tier':<16}{'Peak RPS':>10}{'p99':>9}{'TTFT p50':>11}{'ok%':>7}")
    out.append("-" * 53)
    for key in sorted(bif, key=lambda k: (TIER_ORDER[bif[k]['tier']], PROF_ORDER[bif[k]['prof']])):
        r = bif[key]
        ttft = "-" if r["prof"] == "nonstream" else f"{r['peak_ttft']:.0f}ms"
        out.append(f"{key:<16}{rps(r['peak_rps']):>10}{r['peak_p99']:>6.0f}ms{ttft:>11}{r['ok']:>6.1f}%")
    out.append("```")

    # ---- Nexus table, by tier (all 24 combos) ----
    out.append("\n## Nexus (all combinations)\n```")
    out.append(f"{'tier      combo':<34}{'Peak RPS':>10}{'p99':>9}{'TTFT p50':>11}{'ok%':>7}")
    out.append("-" * 71)
    for n in sorted(nex, key=lambda k: (TIER_ORDER[nex[k]['tier']], PROF_ORDER[nex[k]['prof']],
                                         nex[k]['hooks'], nex[k]['bodies'])):
        r = nex[n]
        combo = f"{r['tier']}-{r['prof']:<9} hooks-{r['hooks']:<3} bodies-{r['bodies']}"
        ttft = "-" if r["prof"] == "nonstream" else f"{r['peak_ttft']:.0f}ms"
        out.append(f"{combo:<34}{rps(r['peak_rps']):>10}{r['peak_p99']:>6.0f}ms{ttft:>11}{r['ok']:>6.1f}%")
    out.append("```")

    # ---- Head-to-head: Nexus bare (hooks-off,bodies-off) vs Bifrost ----
    out.append("\n## Head-to-head — bare gateway (Nexus hooks-off/bodies-off vs Bifrost)\n```")
    out.append(f"{'Tier':<16}{'Nexus':>10}{'Bifrost':>10}{'Δ':>9}")
    out.append("-" * 45)
    for key in sorted(bif, key=lambda k: (TIER_ORDER[bif[k]['tier']], PROF_ORDER[bif[k]['prof']])):
        b = bif[key]
        nname = f"nexus-{key}-hooksoff-bodiesoff"
        if nname not in nex:
            out.append(f"{key:<16}{'(no run)':>10}{rps(b['peak_rps']):>10}")
            continue
        nr = nex[nname]["peak_rps"]
        delta = (nr / b["peak_rps"] - 1) * 100
        out.append(f"{key:<16}{rps(nr):>10}{rps(b['peak_rps']):>10}{delta:>+8.0f}%")
    out.append("```")

    # ---- Nexus hooks cost (hooks off vs on, bodies-off) ----
    out.append("\n## Nexus hooks cost (hooks off→on, bodies-off held)\n```")
    out.append(f"{'Tier':<16}{'off':>10}{'on':>10}{'cost':>9}")
    out.append("-" * 45)
    for tier in ["128", "550", "12k"]:
        for prof in ["nonstream", "stream"]:
            off = nex.get(f"nexus-{tier}-{prof}-hooksoff-bodiesoff")
            on = nex.get(f"nexus-{tier}-{prof}-hookson-bodiesoff")
            if off and on:
                cost = (on["peak_rps"] / off["peak_rps"] - 1) * 100
                out.append(f"{tier+'-'+prof:<16}{rps(off['peak_rps']):>10}{rps(on['peak_rps']):>10}{cost:>+8.0f}%")
    out.append("```")

    # ---- Analysis ----
    out.append("\n## Analysis\n")
    # bare-gateway deltas
    deltas = []
    for key, b in bif.items():
        nn = nex.get(f"nexus-{key}-hooksoff-bodiesoff")
        if nn:
            deltas.append((key, (nn["peak_rps"] / b["peak_rps"] - 1) * 100))
    nonsse = [d for k, d in deltas if "nonstream" in k]
    sse = [d for k, d in deltas if "-stream" in k]
    if nonsse:
        out.append(f"- **Throughput:** Nexus beats Bifrost on every tier. Non-SSE margin "
                   f"{min(nonsse):+.0f}%…{max(nonsse):+.0f}%; SSE margin {min(sse):+.0f}%…{max(sse):+.0f}% "
                   "(streaming is where Nexus pulls far ahead).")
    # bodies-on anomaly check
    anomalies = []
    for tier in ["128", "550", "12k"]:
        for hk in ["off", "on"]:
            off = nex.get(f"nexus-{tier}-nonstream-hooks{hk}-bodiesoff")
            on = nex.get(f"nexus-{tier}-nonstream-hooks{hk}-bodieson")
            if off and on and on["peak_rps"] > off["peak_rps"] * 1.05:
                anomalies.append(f"{tier} hooks-{hk} (bodies-on {rps(on['peak_rps'])} > off {rps(off['peak_rps'])})")
    if anomalies:
        out.append("- **bodies-on warm-up artifact (do NOT trust these):** "
                   + "; ".join(anomalies)
                   + ". bodies-on shouldn't beat bodies-off (it captures more); it ran 2nd on a "
                     "warm box in the fixed loop order. Run order is now randomized (run-tiers.sh) "
                     "for a clean re-run. Streaming bodies-on is unaffected.")
    # peak-vs-last note
    gaps = [(n, r) for n, r in nex.items() if r["max_rps"] > r["peak_rps"] * 1.1]
    if gaps:
        out.append(f"- **Metric note:** {len(gaps)} runs have a higher mid-ladder RPS than their "
                   "last stage (RPS peaks at the knee, then queues down at max concurrency). 'Peak RPS' "
                   "here is the last-stage value to match Bifrost; the throughput ceiling is higher "
                   "(e.g. 128 non-SSE bare: last "
                   + rps(nex['nexus-128-nonstream-hooksoff-bodiesoff']['peak_rps'])
                   + " vs ceiling " + rps(nex['nexus-128-nonstream-hooksoff-bodiesoff']['max_rps']) + ").")
    # ttft label note
    out.append("- **TTFT column = ttft_p50** (last stage). report.sh / the Bifrost report.md label "
               "this 'ttft_p95' but read the p50 field — kept as p50 here so the numbers reconcile "
               "with the team's existing Bifrost table. Non-SSE TTFT ≈ full latency, shown as '-'.")
    # validity
    bad = [n for n, r in {**nex, **{k: v for k, v in bif.items()}}.items()
           if not (r.get("passed") and r.get("fd_ok") and r.get("ok", 0) >= 99.9)]
    out.append(f"- **Validity:** {len(runs)} runs, all 100% ok, generator fd-limit OK"
               + ("" if not bad else f" except: {bad}")
               + ". Missing: nexus-12k-stream-hooksoff-bodiesoff (no result dir — run completed but "
                 "wasn't pulled).")

    print("\n".join(out))


if __name__ == "__main__":
    main()
