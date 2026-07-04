#!/usr/bin/env bash
# ae-report.sh — pull Audit-Endurance campaign results from the control box into the repo and
# render the consolidated report from the template. Run from the LAPTOP, repeatedly — e.g. after
# each row completes; it is idempotent (re-pulls whatever exists, regenerates REPORT.md).
#
#   scripts/bench/ae-report.sh                       # control box found via deploy.env STACK/REGION
#   CONTROL=ec2-user@1.2.3.4 scripts/bench/ae-report.sh   # or point at it explicitly
#
# Pulls ONLY small files (tsv/md/csv/lock/status) — the per-request .jsonl never leaves the rig
# (same discipline as run-campaign's purge). Output:
#   results-audit-endurance/raw/<row>/{phaseA,phaseB}/…   (verbatim from ~/ae-archive)
#   results-audit-endurance/REPORT.md                     (rendered from docs/templates/…tmpl.md)
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
[ -f "$ROOT/deploy.env" ] && . "$ROOT/deploy.env"
REGION="${REGION:-us-east-1}"
DEST="$ROOT/results-audit-endurance"
TMPL="$ROOT/docs/templates/audit-endurance-report.tmpl.md"
[ -f "$TMPL" ] || { echo "✗ template missing: $TMPL" >&2; exit 1; }

# --- find the control box + key --------------------------------------------------------------
if [ -z "${CONTROL:-}" ]; then
  ip="$(aws --region "$REGION" ec2 describe-instances \
        --filters "Name=tag:Role,Values=control" "Name=instance-state-name,Values=running" \
        --query 'Reservations[0].Instances[0].PublicIpAddress' --output text 2>/dev/null)"
  [ -n "$ip" ] && [ "$ip" != "None" ] || { echo "✗ no running control box found (region $REGION) — set CONTROL=user@ip" >&2; exit 1; }
  CONTROL="ec2-user@$ip"
fi
KEY_FILE="${KEY_FILE:-$HOME/.ssh/${KEY_NAME:-}.pem}"
SSHO=(-o StrictHostKeyChecking=no -o BatchMode=yes -o ConnectTimeout=10)
[ -f "$KEY_FILE" ] && SSHO=(-i "$KEY_FILE" "${SSHO[@]}")

# --- pull (small files only; jsonl stays on the rig) ------------------------------------------
mkdir -p "$DEST/raw"
echo "→ pulling ~/ae-archive from $CONTROL …"
rsync -az --prune-empty-dirs \
  --include '*/' --include '*.tsv' --include '*.md' --include '*.csv' --include '*.txt' \
  --exclude '*' \
  -e "ssh ${SSHO[*]}" "$CONTROL:ae-archive/" "$DEST/raw/" 2>/dev/null \
  || { echo "✗ pull failed (is the campaign's archive there yet?)" >&2; exit 1; }
scp "${SSHO[@]}" "$CONTROL:llm-gateway-benchmark/artifacts/SOURCE.lock" "$DEST/raw/SOURCE.lock" >/dev/null 2>&1 || true

# --- render REPORT.md from the template --------------------------------------------------------
python3 - "$TMPL" "$DEST" <<'PY'
import sys, os, glob, datetime, re
tmpl_path, dest = sys.argv[1], sys.argv[2]
raw = os.path.join(dest, "raw")
def rd(p, default=""):
    try: return open(p, encoding="utf-8", errors="replace").read()
    except OSError: return default

# headline table from phaseB-rows.tsv (same rendering as phase-b-soak.sh --table)
rows_tsv = rd(os.path.join(raw, "phaseB-rows.tsv")).strip()
if rows_tsv:
    head = ("| Gateway | Mode | Load req/s | Survived 30 min | Memory bounded | p99 ms | "
            "Records expected | Persisted | **Lost** |\n|---|---|--:|:--:|:--:|--:|--:|--:|--:|\n")
    body = "".join("| " + " | ".join(l.split("\t")[:8]) + f" | **{l.split(chr(9))[8]}** |\n"
                   for l in rows_tsv.splitlines() if l.strip())
    headline = head + body
else:
    headline = "_(no Phase B rows completed yet)_"

# A step's verdict is against a STRICT SLO — "FAIL" must NOT be read as "crashed". Translate each
# verdict+mode into plain language so a reader can't confuse "alive but slow" with "dead".
#   PASS            → sustained (all 3 criteria held)
#   FAIL/latency-runaway → still served 100% + persisted 100%, but p99 > 2s (slow tails, NOT a crash)
#   FAIL/memory-growth   → served + persisted, but RSS climbing (would eventually exhaust memory)
#   FAIL/record-loss     → served requests, but DROPPED audit records (the real durability failure)
#   OOM             → process killed (out of memory) — the only true "death"
def outcome(verdict, mode):
    if verdict == "PASS": return "🟢 sustained"
    if verdict == "OOM":  return "💀 crashed (OOM — process killed)"
    return {
        "latency-runaway": "🟡 alive: 100% served + persisted, but p99 > SLO (slow tails, not a crash)",
        "memory-growth":   "🟠 alive: served + persisted, but memory climbing (would eventually OOM)",
        "record-loss":     "🔴 DROPPED audit records (durability failure) — still served requests",
    }.get(mode, f"FAIL ({mode})")

# phase A summary + per-row detail
summary, detail = [], []
for rowdir in sorted(glob.glob(os.path.join(raw, "*", ""))):
    row = os.path.basename(rowdir.rstrip("/"))
    steps = rd(os.path.join(rowdir, "phaseA", "steps.tsv")).strip().splitlines()
    if len(steps) > 1:
        # durability ceiling = highest rate that persisted 100% (any round); latency-stable ceiling =
        # highest rate PASSing all criteria in ALL rounds. They differ when the top rate is durable
        # but latency-variable (e.g. nexus @24k) — report BOTH so a lone "ceiling" can't mislead.
        pass_rate, dur_rate, crash = 0, 0, "—"
        seen_rates = {}
        def num(x, d=0.0):
            try: return float(x)
            except (ValueError, TypeError): return d   # degenerate post-saturation rows have empty fields
        for l in steps[1:]:
            f = l.split("\t")
            if len(f) < 13: continue
            r = int(num(f[1])); ok = (f[2] == "PASS"); ratio = num(f[12])
            # a step that never actually ran (completed==0 → box wedged past saturation) is not a data
            # point — skip it so it can't be read as a durability pass/fail.
            if num(f[10]) == 0 and not ok: continue
            seen_rates.setdefault(r, []).append(ok)
            if ok: pass_rate = max(pass_rate, r)
            if ratio >= 0.999: dur_rate = max(dur_rate, r)
            if f[2] == "OOM" and crash == "—": crash = f"{r} req/s"
        # latency-stable = highest rate that PASSed in EVERY round it ran
        stable = max((r for r, oks in seen_rates.items() if all(oks)), default=0)
        summary.append(f"| {row} | **{stable or '—'}** | {dur_rate or '—'} | {crash} |")
    for phase in ("phaseA", "phaseB"):
        rep = rd(os.path.join(rowdir, phase, f"PHASE-{phase[-1].upper()}-REPORT.md")).strip()
        if rep:
            rep = re.sub(r"^# ", "#### ", rep, count=1, flags=re.M)
            detail.append(f"### {row} — {phase}\n\n{rep}\n")

tl = rd(os.path.join(raw, "CAMPAIGN_STATUS.txt")).strip().splitlines()[-30:]
out = rd(tmpl_path)
for k, v in {
    "{{DATE}}": datetime.datetime.now().strftime("%Y-%m-%d %H:%M"),
    "{{PROVENANCE}}": rd(os.path.join(raw, "SOURCE.lock"), "(SOURCE.lock not pulled yet)").strip(),
    "{{HEADLINE}}": headline,
    "{{PHASE_A_SUMMARY}}": "\n".join(summary) or "| _(none yet)_ | | | |",
    "{{ROWS}}": "\n".join(detail) or "_(no completed rows yet)_",
    "{{TIMELINE}}": "\n".join(tl) or "(no status yet)",
}.items():
    out = out.replace(k, v)
open(os.path.join(dest, "REPORT.md"), "w").write(out)
print(f"✓ rendered {os.path.join(dest,'REPORT.md')}  (rows with Phase A data: {len(summary)})")
PY
echo "✓ done — results under $DEST/ (raw/ + REPORT.md)"
