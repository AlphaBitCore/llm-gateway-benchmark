#!/usr/bin/env bash
# run-campaign.sh — hands-off: benchmark a SET of gateways, N rounds each, ONE box at a time,
# fully unattended. Per gateway it brings the box UP + provisions, runs the whole prompt-size
# tier suite (run-tiers.sh) ROUNDS times — deleting the huge per-request .jsonl after each round
# and archiving the reports into v<r>/<gw>/ — then brings the box DOWN before moving to the next
# gateway.
#
# Launch it so it CANNOT be killed by an SSH logout (the campaign runs for hours):
#
#   # BEST — a transient user service; survives logout (control box has loginctl enable-linger):
#   systemd-run --user --unit=gw-campaign --working-directory="$PWD" \
#     bash -lc 'GATEWAYS="bifrost litellm kong portkey tensorzero agentgateway" scripts/bench/run-campaign.sh'
#   journalctl --user -u gw-campaign -f          # follow;  systemctl --user stop gw-campaign  to stop
#
#   # OR — plain nohup (also fine, linger keeps the user manager alive after logout):
#   GATEWAYS="bifrost litellm kong portkey tensorzero agentgateway" nohup scripts/bench/run-campaign.sh > ~/campaign.log 2>&1 &
#   tail -f ~/campaign.log
#
# Liveness at a glance (HEARTBEAT is refreshed every 30s; STALE == the campaign died):
#   cat ~/results-archive/HEARTBEAT            # e.g. "ALIVE 2026-… | bifrost v2/2 — running the tier suite…"
#   cat ~/results-archive/CAMPAIGN_STATUS.txt  # full timeline
#
# Archive layout — ROUND first, then gateway (so each round vN is a complete cross-gateway set):
#   ARCHIVE/v1/bifrost/<tier>/report.md   ARCHIVE/v1/litellm/…   …
#   ARCHIVE/v2/bifrost/<tier>/report.md   ARCHIVE/v2/litellm/…   …
#
# WHY archive between rounds: run-tiers.sh uses DETERMINISTIC RUN_IDs (<gw>-<tier>, no timestamp)
# and SKIPS any cycle whose results/<run-id>/report.md already exists. So a 2nd round with the 1st
# still in results/ would be silently skipped. Moving each finished round out of results/ first
# makes every round run fresh.
#
# DISK: the per-request results-*.jsonl files are the disk hog (millions of lines at high RPS).
# After each round they are DELETED on both the control box (results/) and the loadtest box
# (/var/log/perf-bench) — only report.md + summaries/csv/prom + monitor/ are archived (all small).
#
# Knobs (inline env — no config file, same style as the rest of the bench suite):
#   GATEWAYS    REQUIRED — list the gateways to test, e.g. "bifrost litellm kong portkey tensorzero agentgateway".
#               NO default on purpose: you name the set every run, so the tested set is always visible
#               in the command and nothing hidden in the script can run later by accident. nexus is
#               never implied — it runs ONLY if you put it in GATEWAYS.
#   SKIP        default ""    (space-separated gateways to drop from GATEWAYS this run, e.g. SKIP="kong")
#   ROUNDS      default 2     (N rounds → v1 … vN)
#   ARCHIVE     default ~/results-archive
#   EXPECT_TIERS default 6    (tiers per round for a non-nexus gw — only used to flag PARTIAL rounds)
#   CLEAN_LOADTEST_JSONL default 1  (also purge jsonl on the loadtest box over ssh; 0 = control box only)
#   KEEP_UP     default 0     (1 = do NOT auto-down each gateway after its rounds — leave it up)
#   FORCE       default 0     (1 = start even if a run-tiers/bench.sh is already running — DANGEROUS:
#                              two generators double-load the box and corrupt results)
#
# Resumable: a round whose ARCHIVE/v<r>/<gw>/ already holds reports is SKIPPED; a gateway whose
# ALL rounds are archived is skipped without even touching its box. So re-running after a crash/stop
# picks up exactly where it left off. A gateway that fails to come up is logged and skipped; the
# campaign continues. ONE box at a time (down current → up next), so only mock + loadtest + the box
# under test are ever up.
set -uo pipefail
BENCH_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$BENCH_DIR/../.." && pwd)"
GW_SH="$ROOT/scripts/gateway.sh"
INV="${INVENTORY:-$ROOT/ansible/inventory.ini}"

GATEWAYS="${GATEWAYS:-}"   # REQUIRED — no default (see header); name the gateways explicitly each run
SKIP="${SKIP:-}"
ROUNDS="${ROUNDS:-2}"
ARCHIVE="${ARCHIVE:-$HOME/results-archive}"
EXPECT_TIERS="${EXPECT_TIERS:-6}"
CLEAN_LOADTEST_JSONL="${CLEAN_LOADTEST_JSONL:-1}"
KEEP_UP="${KEEP_UP:-0}"
FORCE="${FORCE:-0}"
STATUS="$ARCHIVE/CAMPAIGN_STATUS.txt"

SELF=$$
HEARTBEAT="$ARCHIVE/HEARTBEAT"
PHASEFILE="$ARCHIVE/.phase"
log(){ echo "[$(date +'%Y-%m-%dT%H:%M:%S')] $*"; }
set_phase(){ mkdir -p "$ARCHIVE"; printf '%s\n' "$*" > "$PHASEFILE"; }
note(){ mkdir -p "$ARCHIVE"; echo "[$(date +'%Y-%m-%dT%H:%M:%S')] $*" >> "$STATUS"; set_phase "$*"; log "$*"; }

[ -x "$GW_SH" ] || { echo "✗ missing $GW_SH" >&2; exit 1; }

# GATEWAYS is required — no default, so the set under test is always spelled out in the command
# (nothing baked into the script can run by surprise; nexus runs ONLY if you name it).
[ -n "$GATEWAYS" ] || { echo "✗ set GATEWAYS explicitly, e.g.:" >&2;
  echo "    GATEWAYS=\"bifrost litellm kong portkey tensorzero agentgateway\" nohup scripts/bench/run-campaign.sh > ~/campaign.log 2>&1 &" >&2; exit 1; }

# Guard: never start a campaign while another generator is live (it would double-load the box).
existing="$(pgrep -af 'bench/(run-tiers|bench)\.sh' 2>/dev/null | grep -v 'run-campaign' || true)"
if [ "$FORCE" != "1" ] && [ -n "$existing" ]; then
  echo "✗ a run-tiers/bench.sh is already running — refusing to start (would double-load the box):" >&2
  echo "$existing" >&2
  echo "  wait for it to finish (or kill it), then re-run.  FORCE=1 overrides — DANGEROUS." >&2
  exit 1
fi

# Heartbeat — prove the campaign is still alive (and wasn't OOM/logout-killed). A background loop
# stamps $HEARTBEAT every 30s with the current phase; it self-exits the moment this script dies
# (kill -0 probe), even on SIGKILL. So a STALE HEARTBEAT (mtime older than ~1 min) == the campaign
# is gone. Check liveness any time with:  cat "$HEARTBEAT"   (or: stat -c %y "$HEARTBEAT")
mkdir -p "$ARCHIVE"; set_phase "starting"
( while kill -0 "$SELF" 2>/dev/null; do
    printf 'ALIVE %s pid=%s | %s\n' "$(date +'%Y-%m-%dT%H:%M:%S')" "$SELF" "$(cat "$PHASEFILE" 2>/dev/null)" > "$HEARTBEAT"
    sleep 30
  done ) &
HB_PID=$!
trap 'kill "$HB_PID" 2>/dev/null; rm -f "$HEARTBEAT"' EXIT

# Finished tier reports for a gateway currently sitting in results/.
count_reports(){ local d n=0; for d in "$ROOT"/results/"$1"-*/; do [ -f "$d/report.md" ] && n=$((n+1)); done; echo "$n"; }
# Is that gateway's box up (its inventory group has a host line)?
group_has_host(){ awk -v g="[$1]" '$0==g{f=1;next} /^\[/{f=0} f&&NF&&$0!~/^#/{print;exit}' "$INV" 2>/dev/null | grep -q .; }
# Has round <r> for <gw> already been archived?
round_archived(){ local d="$ARCHIVE/v$1/$2"; [ -d "$d" ] && ls "$d"/*/report.md >/dev/null 2>&1; }
# Delete the giant per-request jsonl (control box always; loadtest box best-effort) — keeps disk sane.
purge_jsonl(){ # <gw>
  find "$ROOT"/results/"$1"-* -name '*.jsonl' -type f -delete 2>/dev/null || true
  if [ "$CLEAN_LOADTEST_JSONL" = "1" ]; then
    ssh -o BatchMode=yes -o ConnectTimeout=10 -o StrictHostKeyChecking=no loadtest \
      "find /var/log/perf-bench -name '*.jsonl' -type f -delete" >/dev/null 2>&1 \
      || note "warn: could not purge jsonl on the loadtest box (ssh loadtest failed) — its disk may grow"
  fi
}

# Drop any SKIP'd gateways from the run (nexus is already absent from the default list).
if [ -n "$SKIP" ]; then
  _kept=""
  for gw in $GATEWAYS; do
    case " $SKIP " in *" $gw "*) note "excluding $gw (SKIP)"; continue ;; esac
    _kept="$_kept $gw"
  done
  GATEWAYS="$(echo $_kept | xargs)"
fi
[ -n "$GATEWAYS" ] || { echo "✗ no gateways left to run (check GATEWAYS / SKIP)" >&2; exit 1; }

# Find the campaign gateway that's already up (one-at-a-time model); down any extra so we start clean.
cur_up=""
for gw in $GATEWAYS; do
  group_has_host "$gw" || continue
  if [ -z "$cur_up" ]; then cur_up="$gw"
  else note "pre-cleanup: $gw also up — bringing it down (campaign runs one box at a time)"; "$GW_SH" down "$gw" || note "warn: down $gw failed"; fi
done
[ -n "$cur_up" ] && log "currently up: $cur_up"

note "=== CAMPAIGN START — gateways:[$GATEWAYS]  rounds:$ROUNDS (v1..v$ROUNDS)  archive:$ARCHIVE ==="
overall_fail=0

for gw in $GATEWAYS; do
  # Which rounds still need doing? (skip the whole gateway — don't even touch its box — if none.)
  pending=""
  for r in $(seq 1 "$ROUNDS"); do round_archived "$r" "$gw" || pending="$pending $r"; done
  pending="$(echo $pending | xargs)"
  if [ -z "$pending" ]; then note ">>> $gw — all $ROUNDS round(s) already archived — skip"; continue; fi

  note ">>> GATEWAY $gw — rounds to run: v[$pending]"
  # Free any OTHER box that's up, then bring this one up + provision (down old → up new).
  if [ -n "$cur_up" ] && [ "$cur_up" != "$gw" ]; then "$GW_SH" down "$cur_up" || note "warn: down $cur_up failed"; cur_up=""; fi
  # ALWAYS run gateway.sh up (idempotent: CFN no-op + Ansible re-provision) — do NOT skip when the box
  # is already "up" in the inventory. A pre-existing box can be up-but-unprovisioned/stale (e.g. a left-
  # over nexus box with no services); skipping provisioning there benchmarks an empty box → 0 reports.
  if "$GW_SH" up "$gw"; then cur_up="$gw"
  else note "ERROR: $gw failed to come up — skipping it"; "$GW_SH" down "$gw" >/dev/null 2>&1 || true; cur_up=""; overall_fail=1; continue; fi

  for r in $pending; do
    dest="$ARCHIVE/v$r/$gw"
    note "$gw v$r/$ROUNDS — running the tier suite (this takes a while)…"
    GATEWAY="$gw" "$BENCH_DIR/run-tiers.sh" || note "warn: $gw v$r run-tiers returned non-zero (continuing)"
    n="$(count_reports "$gw")"
    purge_jsonl "$gw"                                    # drop the big jsonl BEFORE archiving (disk)
    if [ "$n" -eq 0 ]; then
      note "ERROR: $gw v$r produced 0 reports — NOT archiving; check the log above"; overall_fail=1
    else
      mkdir -p "$dest"
      mv "$ROOT"/results/"$gw"-*/ "$dest"/ 2>/dev/null || true   # clears results/<gw>-* so the next round runs fresh
      if [ "$n" -lt "$EXPECT_TIERS" ]; then note "$gw v$r — PARTIAL: $n/$EXPECT_TIERS tiers → $dest"; overall_fail=1
      else note "$gw v$r — DONE: $n tiers → $dest"; fi
    fi
  done

  # Auto-close this gateway after its rounds (free vCPU + cost), unless told to keep it up.
  if [ "$KEEP_UP" = "1" ]; then
    note "$gw — all rounds done; KEEP_UP=1 so leaving the box up"
  else
    note "$gw — all rounds done; bringing the box down"
    "$GW_SH" down "$gw" || note "warn: down $gw failed"
    cur_up=""
  fi
done

note "=== CAMPAIGN COMPLETE — reports under $ARCHIVE/v<r>/<gw>/ ==="
for r in $(seq 1 "$ROUNDS"); do
  for gw in $GATEWAYS; do
    d="$ARCHIVE/v$r/$gw"
    [ -d "$d" ] && note "  v$r/$gw: $(ls -1d "$d"/*/ 2>/dev/null | wc -l | tr -d ' ') tiers"
  done
done
[ "$overall_fail" = "0" ] && note "ALL GOOD." || note "completed WITH some failures/partials — check the log."
exit "$overall_fail"
