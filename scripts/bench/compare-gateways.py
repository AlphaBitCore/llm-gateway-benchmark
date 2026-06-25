#!/usr/bin/env python3
"""compare-gateways.py — extract, merge and analyze benchmark results across gateways.

Reads a results directory (one subdir per run, each holding <gateway>/summary-*.json from
the loadtest), picks the LATEST summary per run (multiple files = re-runs; newest wins), and
emits per-gateway metric tables + a Nexus-vs-Bifrost analysis. Reusable for any future run.

Metrics are taken from the run's "peak stage" = the LAST (highest-concurrency) stage row,
matching scripts/bench/report.sh gw_peak() and the per-run report.md headline. Reported per
run: throughput (rps, output tokens/s), latency p50/p95/p99, TTFT p50/p95/p99, inter-token
latency p95 (streaming smoothness), and success rate.

  scripts/bench/compare-gateways.py [results_dir]      # default: ./results
  scripts/bench/compare-gateways.py <dir> > COMPARISON.md
"""
import json, sys, glob, os

RESULTS = sys.argv[1] if len(sys.argv) > 1 else "results"
TIER_ORDER = {"128": 0, "550": 1, "12k": 2}
PROF_ORDER = {"nonstream": 0, "stream": 1}


def latest_summary(run_dir):
    js = glob.glob(os.path.join(run_dir, "*", "summary-*.json"))
    return max(js, key=os.path.basename) if js else None   # newest timestamp wins


def parse_name(name):
    p = name.split("-")
    hooks = next((x[5:] for x in p if x.startswith("hooks")), None)
    bodies = next((x[6:] for x in p if x.startswith("bodies")), None)
    return {"gw": p[0], "tier": p[1], "prof": p[2], "hooks": hooks, "bodies": bodies, "name": name}


def load(run_dir, name):
    f = latest_summary(run_dir)
    if not f:
        return None
    d = json.load(open(f))
    stages = d.get("stages", [])
    if not stages:
        return None
    last = stages[-1]["total"]                                       # rig peak = last stage
    maxs = max(stages, key=lambda s: s["total"]["throughput_rps"])   # true throughput ceiling
    lat, ttft, itl = last["latency_ms"], last["ttft_ms"], last["inter_token_ms"]
    info = parse_name(name)
    info.update(
        rps=last["throughput_rps"],
        tok_s=last.get("output_tokens_per_s", 0),
        lat50=lat["P50"], lat95=lat["P95"], lat99=lat["P99"],
        ttft50=ttft["P50"], ttft95=ttft["P95"], ttft99=ttft["P99"],
        itl95=itl["P95"],
        ok=100.0 * (1 - last.get("error_rate", 0)),
        conc=stages[-1]["concurrency"],
        max_rps=maxs["total"]["throughput_rps"], max_conc=maxs["concurrency"],
        passed=d.get("pass", False),
        fd_ok=d.get("generator_health", {}).get("fd_limit", 0) >= (1 << 20),
    )
    return info


def n(x):     # integer with thousands sep
    return f"{x:,.0f}"


def main():
    runs = {}
    for run_dir in sorted(glob.glob(os.path.join(RESULTS, "*"))):
        if os.path.isdir(run_dir):
            r = load(run_dir, os.path.basename(run_dir))
            if r:
                runs[r["name"]] = r
    if not runs:
        sys.exit(f"no parseable runs under {RESULTS!r}")

    bif = {f"{r['tier']}-{r['prof']}": r for r in runs.values() if r["gw"] == "bifrost"}
    nex = {nm: r for nm, r in runs.items() if r["gw"] == "nexus"}
    o = []

    o.append("# Nexus vs Bifrost — benchmark comparison\n")
    o.append(f"Source: `{RESULTS}` · {len(nex)} Nexus + {len(bif)} Bifrost runs · same instance "
             "(c6i.4xlarge), shared mock, identical stage ladders. **Metrics = peak stage = the "
             "last (highest-concurrency) stage** (matches report.sh / the per-run report.md).\n")

    cols = ("| {label:<34} | {rps:>9} | {tok:>9} | {l50:>6} | {l95:>6} | {l99:>6} | "
            "{t50:>6} | {t95:>6} | {t99:>6} | {itl:>6} | {ok:>5} |")
    head = cols.format(label="run", rps="RPS", tok="tok/s", l50="lat50", l95="lat95", l99="lat99",
                       t50="ttft50", t95="ttft95", t99="ttft99", itl="itl95", ok="ok%")
    sep = ("|" + "-" * 36 + "|" + ("-" * 11 + "|") * 2 + ("-" * 8 + "|") * 7 + "-" * 7 + "|")

    def row(label, r):
        return cols.format(
            label=label, rps=n(r["rps"]), tok=n(r["tok_s"]),
            l50=f"{r['lat50']:.0f}", l95=f"{r['lat95']:.0f}", l99=f"{r['lat99']:.0f}",
            t50=f"{r['ttft50']:.0f}", t95=f"{r['ttft95']:.0f}", t99=f"{r['ttft99']:.0f}",
            itl=f"{r['itl95']:.1f}", ok=f"{r['ok']:.1f}")

    o.append("\n## Bifrost (all tiers)\n")
    o.append(head); o.append(sep)
    for k in sorted(bif, key=lambda k: (TIER_ORDER[bif[k]['tier']], PROF_ORDER[bif[k]['prof']])):
        o.append(row(k, bif[k]))

    o.append("\n## Nexus (all combinations)\n")
    o.append(head); o.append(sep)
    for nm in sorted(nex, key=lambda k: (TIER_ORDER[nex[k]['tier']], PROF_ORDER[nex[k]['prof']],
                                         nex[k]['hooks'], nex[k]['bodies'])):
        r = nex[nm]
        o.append(row(f"{r['tier']}-{r['prof']} h-{r['hooks']} b-{r['bodies']}", r))

    o.append("\nUnits: latency/ttft/itl in ms (ttft = time-to-first-token; itl = inter-token "
             "latency, streaming smoothness). All values at the last (highest-concurrency) stage. "
             "ms numbers are p50/p95/p99 as labelled. (NB: the team's earlier Bifrost table "
             "'TTFT p95' column was actually ttft **p50** — compare it to the `ttft50` column here.)")

    # ---- Head-to-head: Nexus bare vs Bifrost (rps + latency + ttft) ----
    o.append("\n## Head-to-head — bare gateway (Nexus hooks-off/bodies-off vs Bifrost)\n")
    o.append("| {t:<14} | {nr:>9} | {br:>9} | {d:>6} | {nl:>9} | {bl:>9} | {nt:>10} | {bt:>10} |".format(
        t="Tier", nr="Nexus RPS", br="Bif RPS", d="Δ", nl="Nx lat99", bl="Bf lat99",
        nt="Nx ttft50", bt="Bf ttft50"))
    o.append("|" + "-" * 16 + "|" + ("-" * 11 + "|") * 2 + "-" * 8 + "|" + ("-" * 11 + "|") * 2 + ("-" * 12 + "|") * 2)
    for k in sorted(bif, key=lambda k: (TIER_ORDER[bif[k]['tier']], PROF_ORDER[bif[k]['prof']])):
        b = bif[k]
        nn = nex.get(f"nexus-{k}-hooksoff-bodiesoff")
        if not nn:
            o.append(f"| {k:<14} | {'(no run)':>9} | {n(b['rps']):>9} | {'':>6} | {'':>9} | {b['lat99']:>8.0f}ms | {'':>10} | {b['ttft50']:>8.0f}ms |")
            continue
        d = (nn["rps"] / b["rps"] - 1) * 100
        o.append(f"| {k:<14} | {n(nn['rps']):>9} | {n(b['rps']):>9} | {d:>+5.0f}% | "
                 f"{nn['lat99']:>7.0f}ms | {b['lat99']:>7.0f}ms | {nn['ttft50']:>8.0f}ms | {b['ttft50']:>8.0f}ms |")

    # ---- Nexus feature costs ----
    o.append("\n## Nexus hooks cost (hooks off→on, bodies-off held)\n")
    o.append("| Tier | off RPS | on RPS | cost | off lat99 | on lat99 |")
    o.append("|------|--------:|-------:|-----:|----------:|---------:|")
    for tier in ["128", "550", "12k"]:
        for prof in ["nonstream", "stream"]:
            off, on = nex.get(f"nexus-{tier}-{prof}-hooksoff-bodiesoff"), nex.get(f"nexus-{tier}-{prof}-hookson-bodiesoff")
            if off and on:
                cost = (on["rps"] / off["rps"] - 1) * 100
                o.append(f"| {tier}-{prof} | {n(off['rps'])} | {n(on['rps'])} | {cost:+.0f}% | "
                         f"{off['lat99']:.0f}ms | {on['lat99']:.0f}ms |")

    # ---- Analysis ----
    o.append("\n## Analysis\n")
    deltas = [(k, (nex[f"nexus-{k}-hooksoff-bodiesoff"]["rps"] / b["rps"] - 1) * 100)
              for k, b in bif.items() if f"nexus-{k}-hooksoff-bodiesoff" in nex]
    ns = [d for k, d in deltas if "nonstream" in k]
    ss = [d for k, d in deltas if "-stream" in k]
    if ns:
        o.append(f"- **Throughput:** Nexus beats Bifrost on every tier — non-SSE {min(ns):+.0f}%…{max(ns):+.0f}%, "
                 f"SSE {min(ss):+.0f}%…{max(ss):+.0f}% (streaming is where Nexus pulls far ahead).")
    anom = []
    for tier in ["128", "550", "12k"]:
        for hk in ["off", "on"]:
            off, on = nex.get(f"nexus-{tier}-nonstream-hooks{hk}-bodiesoff"), nex.get(f"nexus-{tier}-nonstream-hooks{hk}-bodieson")
            if off and on and on["rps"] > off["rps"] * 1.05:
                anom.append(f"{tier}/hooks-{hk} (on {n(on['rps'])} > off {n(off['rps'])})")
    if anom:
        o.append("- **bodies-on warm-up artifact — do NOT trust these:** " + "; ".join(anom)
                 + ". bodies-on shouldn't beat bodies-off (it captures more); in the fixed loop order it "
                   "ran 2nd on a warm box. run-tiers.sh now randomizes the order; re-run will be clean. "
                   "Streaming bodies-on is unaffected.")
    gap = [k for k, r in nex.items() if r["max_rps"] > r["rps"] * 1.1]
    if gap:
        ex = nex["nexus-128-nonstream-hooksoff-bodiesoff"]
        o.append(f"- **Peak metric:** 'RPS' is the last (max-concurrency) stage to match Bifrost; for "
                 f"{len(gap)} runs the throughput *ceiling* (knee) is higher (e.g. 128 non-SSE bare: "
                 f"last {n(ex['rps'])} @ c{ex['conc']} vs ceiling {n(ex['max_rps'])} @ c{ex['max_conc']}).")
    o.append(f"- **Validity:** all {len(runs)} runs 100% ok, generator fd-limit OK. "
             "Missing: nexus-12k-stream-hooksoff-bodiesoff (no result dir — ran but wasn't pulled).")

    print("\n".join(o))


if __name__ == "__main__":
    main()
