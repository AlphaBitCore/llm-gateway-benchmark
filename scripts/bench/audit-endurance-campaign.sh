#!/usr/bin/env bash
# audit-endurance-campaign.sh — hands-off: run the whole Audit-Endurance FIELD (Phase A governed
# ceiling + Phase B endurance soak) row by row, ONE gateway box at a time. This is the
# Audit-Endurance twin of run-campaign.sh: same up→run→archive→down loop, heartbeat, status file,
# and resume-after-interruption. Rounds default to 2 INSIDE phase-a/phase-b (spec §1 n=2).
#
# Launch (survives logout; control box has linger):
#   ROWS="bifrost agentgateway nexus-scanoff nexus-scanon litellm" \
#     nohup scripts/bench/audit-endurance-campaign.sh > ~/ae-campaign.log 2>&1 &
#   tail -f ~/ae-campaign.log
# Liveness:  cat ~/ae-archive/HEARTBEAT        (STALE mtime == campaign died)
# Timeline:  cat ~/ae-archive/CAMPAIGN_STATUS.txt
# Headline:  PHASE_B_ROWS=~/ae-archive/phaseB-rows.tsv scripts/bench/phase-b-soak.sh --table
#
# ROWS (REQUIRED, explicit — same rationale as run-campaign's GATEWAYS): the 5-row spec-v2 field is
#   bifrost agentgateway nexus-scanoff nexus-scanon litellm
# nexus-scanoff/nexus-scanon share the nexus box (hooks toggled via the EXISTING setup.sh, which
# also runs the PII gate). litellm's Phase B load = 0.8 × its own Phase A ceiling, parsed from its
# Phase A steps.tsv automatically (spec §1).
#
# Per row: gateway.sh up <gw> (brings its dedicated *-db box) → [nexus: setup.sh hooks toggle] →
# Phase A (full ladder, ROUNDS rounds) → Phase B (30min soak + minute-15 fault, ROUNDS rounds,
# appends its row to the shared headline table) → purge the loadtest box's jsonl → next row
# (down the box when the next row uses a different gateway; KEEP_UP=1 to never down).
#
# Resumable: a row whose phaseB/PHASE-B-REPORT.md is archived is skipped entirely; a row with
# Phase A archived but not Phase B resumes at Phase B.
#
# Knobs: ROWS (required) · ROUNDS (2) · ARCHIVE (~/ae-archive) · KEEP_UP (0) · SKIP ("")
#        plus everything phase-a/phase-b accept (STEP_DUR, RATES, LOAD, SETTLE …) passes through.
set -uo pipefail
BENCH_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$BENCH_DIR/../.." && pwd)"
GW_SH="$ROOT/scripts/gateway.sh"
INV="${INVENTORY:-$ROOT/ansible/inventory.ini}"

ROWS="${ROWS:-}"
SKIP="${SKIP:-}"
ROUNDS="${ROUNDS:-2}"
ARCHIVE="${ARCHIVE:-$HOME/ae-archive}"
KEEP_UP="${KEEP_UP:-0}"
STATUS="$ARCHIVE/CAMPAIGN_STATUS.txt"
HEARTBEAT="$ARCHIVE/HEARTBEAT"
PHASEFILE="$ARCHIVE/.phase"
export PHASE_B_ROWS="$ARCHIVE/phaseB-rows.tsv"    # all rows append to ONE headline table

SELF=$$
log(){ echo "[$(date +'%Y-%m-%dT%H:%M:%S')] $*"; }
set_phase(){ mkdir -p "$ARCHIVE"; printf '%s\n' "$*" > "$PHASEFILE"; }
note(){ mkdir -p "$ARCHIVE"; echo "[$(date +'%Y-%m-%dT%H:%M:%S')] $*" >> "$STATUS"; set_phase "$*"; log "$*"; }

[ -x "$GW_SH" ] || { echo "✗ missing $GW_SH" >&2; exit 1; }

# Self-guard: enable user lingering. Without it, systemd tears down this user's slice the moment the
# LAST SSH session for the user closes (Linger=no) — killing even nohup/setsid children. A fresh
# control box that skipped control-bootstrap.sh has Linger=no, which silently killed a 300s step
# mid-run each time an SSH session cycled (short steps finished before the next session closed, so it
# looked like a step-duration bug). Idempotent; needs sudo (control's ec2-user has it).
if command -v loginctl >/dev/null && [ "$(loginctl show-user "$(id -un)" -p Linger --value 2>/dev/null)" != yes ]; then
  sudo loginctl enable-linger "$(id -un)" 2>/dev/null \
    && echo "→ enabled user lingering (detached runs now survive SSH logout)" \
    || echo "⚠ could NOT enable-linger — long runs may die on SSH logout; run: sudo loginctl enable-linger $(id -un)" >&2
fi

[ -n "$ROWS" ] || { echo "✗ set ROWS explicitly, e.g.:" >&2;
  echo "    ROWS=\"bifrost agentgateway nexus-scanoff nexus-scanon litellm\" nohup scripts/bench/audit-endurance-campaign.sh > ~/ae-campaign.log 2>&1 &" >&2; exit 1; }

# Never start while another generator is live (same guard as run-campaign).
existing="$(pgrep -af 'bench/(run-tiers|bench|phase-a-ceiling|phase-b-soak)\.sh' 2>/dev/null | grep -v 'audit-endurance-campaign' || true)"
if [ "${FORCE:-0}" != "1" ] && [ -n "$existing" ]; then
  echo "✗ another bench run is live — refusing to double-load the box:" >&2; echo "$existing" >&2; exit 1
fi

# Heartbeat (identical mechanism to run-campaign.sh).
mkdir -p "$ARCHIVE"; set_phase "starting"
( while kill -0 "$SELF" 2>/dev/null; do
    printf 'ALIVE %s pid=%s | %s\n' "$(date +'%Y-%m-%dT%H:%M:%S')" "$SELF" "$(cat "$PHASEFILE" 2>/dev/null)" > "$HEARTBEAT"
    sleep 30
  done ) &
HB_PID=$!
trap 'kill "$HB_PID" 2>/dev/null; rm -f "$HEARTBEAT"' EXIT

row_gw(){ case "$1" in nexus-*) echo nexus;; *) echo "$1";; esac; }
row_hooks(){ case "$1" in nexus-scanon) echo on;; nexus-scanoff) echo off;; *) echo "";; esac; }
group_has_host(){ awk -v g="[$1]" '$0==g{f=1;next} /^\[/{f=0} f&&NF&&$0!~/^#/{print;exit}' "$INV" 2>/dev/null | grep -q .; }
purge_jsonl(){ ssh -o BatchMode=yes -o ConnectTimeout=10 -o StrictHostKeyChecking=no loadtest \
  "find /var/log/perf-bench -name '*.jsonl' -type f -delete" >/dev/null 2>&1 || true; }
# Highest PASS rate from a Phase A steps.tsv → the governed ceiling (0 if none).
ceiling_of(){ awk -F'\t' 'NR>1 && $3=="PASS" {if($2+0>m)m=$2+0} END{print m+0}' "$1" 2>/dev/null; }

# Drop SKIP'd rows.
if [ -n "$SKIP" ]; then
  _kept=""; for row in $ROWS; do case " $SKIP " in *" $row "*) note "excluding $row (SKIP)";; *) _kept="$_kept $row";; esac; done
  ROWS="$(echo $_kept | xargs)"
fi
[ -n "$ROWS" ] || { echo "✗ no rows left (ROWS/SKIP)" >&2; exit 1; }

# Pre-cleanup (same as run-campaign.sh): find which of this campaign's gateways is ALREADY up —
# adopt the first as cur_up (an idempotent `up` will just re-provision it), down any extras so the
# one-box-at-a-time model holds from the start.
cur_up=""
_seen=""
for row in $ROWS; do
  g="$(row_gw "$row")"
  case " $_seen " in *" $g "*) continue;; esac; _seen="$_seen $g"
  group_has_host "$g" || continue
  if [ -z "$cur_up" ]; then cur_up="$g"; log "pre-cleanup: $g already up — will reuse it"
  else note "pre-cleanup: $g also up — bringing it down (one box at a time)"; "$GW_SH" down "$g" || note "warn: down $g failed"; fi
done

note "=== AUDIT-ENDURANCE CAMPAIGN START — rows:[$ROWS] rounds:$ROUNDS archive:$ARCHIVE ==="
overall_fail=0

for row in $ROWS; do
  gw="$(row_gw "$row")"; hooks="$(row_hooks "$row")"
  adir="$ARCHIVE/$row"
  if [ -f "$adir/phaseB/PHASE-B-REPORT.md" ]; then note ">>> $row — Phase B already archived — skip"; continue; fi
  note ">>> ROW $row (gw=$gw${hooks:+, hooks=$hooks})"

  # one box at a time: down the previous gateway if this row uses a different one
  if [ -n "$cur_up" ] && [ "$cur_up" != "$gw" ]; then
    note "bringing $cur_up down (one box at a time)"; "$GW_SH" down "$cur_up" || note "warn: down $cur_up failed"; cur_up=""; cur_provisioned=0
  fi
  # ALWAYS up (idempotent CFN + re-provision) unless THIS campaign already provisioned this exact gw
  # (nexus-scanoff → nexus-scanon reuse). A pre-adopted box may be up-but-stale (run-campaign's rule),
  # so pre-adoption alone never skips the up.
  if [ "$cur_up" != "$gw" ] || [ "${cur_provisioned:-0}" != 1 ]; then
    if "$GW_SH" up "$gw"; then cur_up="$gw"; cur_provisioned=1
    else note "ERROR: $gw failed to come up — skipping row $row"; overall_fail=1; continue; fi
  fi

  # nexus rows: toggle content hooks via the EXISTING setup.sh (also runs the PII/Vectorscan gate).
  if [ -n "$hooks" ]; then
    note "$row — setup.sh: NEXUS_HOOKS=$hooks (+ PII gate)"
    GATEWAY=nexus NEXUS_HOOKS="$hooks" BENCH_ASSUME_YES=1 bash "$BENCH_DIR/setup.sh" \
      || { note "ERROR: setup.sh hooks=$hooks failed — skipping row $row"; overall_fail=1; continue; }
  fi

  # ---- Phase A (governed ceiling) — resumable per row ----
  if [ -f "$adir/phaseA/PHASE-A-REPORT.md" ]; then
    note "$row — Phase A already archived — skip to Phase B"
  else
    note "$row — PHASE A (full ladder × $ROUNDS rounds)…"
    # `env` prefix is REQUIRED: ${hooks:+NEXUS_HOOKS="$hooks"} expands at RUNTIME, so bash does NOT
    # treat the result as an assignment prefix (the parser already decided) — without `env` it becomes
    # a command word → "NEXUS_HOOKS=off: command not found" and Phase A never runs. env parses its own
    # leading NAME=value args at runtime, so it handles the conditional var correctly (as phase-b does).
    env ARCHIVE="$adir/phaseA" ROUNDS="$ROUNDS" GW="$gw" ${hooks:+NEXUS_HOOKS="$hooks"} \
      bash "$BENCH_DIR/phase-a-ceiling.sh" || { note "warn: $row Phase A returned non-zero"; overall_fail=1; }
    purge_jsonl
  fi
  ceiling="$(ceiling_of "$adir/phaseA/steps.tsv")"
  note "$row — governed ceiling: ${ceiling:-0} req/s"

  # ---- Phase B (endurance soak; litellm at 0.8× its own ceiling) ----
  extra=()
  if [ "$gw" = litellm ]; then
    if [ "${ceiling:-0}" -gt 0 ]; then extra=(LITELLM_CEILING="$ceiling")
    else note "ERROR: litellm has no Phase A ceiling — cannot size Phase B (spec §1); skipping its soak"; overall_fail=1; continue; fi
  fi
  note "$row — PHASE B (soak × $ROUNDS rounds, minute-15 fault)…"
  env ARCHIVE="$adir/phaseB" ROUNDS="$ROUNDS" GW="$gw" ROW_LABEL="$row" PHASE_B_ROWS="$PHASE_B_ROWS" \
      ${hooks:+NEXUS_HOOKS="$hooks"} "${extra[@]}" \
      bash "$BENCH_DIR/phase-b-soak.sh" || { note "warn: $row Phase B returned non-zero"; overall_fail=1; }
  purge_jsonl
  note "$row — row complete"
done

# close the last box (cost), unless told otherwise
if [ -n "$cur_up" ] && [ "$KEEP_UP" != "1" ]; then
  note "bringing $cur_up down (campaign end)"; "$GW_SH" down "$cur_up" || note "warn: down $cur_up failed"
fi

note "=== CAMPAIGN COMPLETE — headline table: ==="
bash "$BENCH_DIR/phase-b-soak.sh" --table | tee -a "$STATUS"
[ "$overall_fail" = "0" ] && note "ALL GOOD." || note "completed WITH failures/partials — check $STATUS."
exit "$overall_fail"
