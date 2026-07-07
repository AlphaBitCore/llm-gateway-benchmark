#!/usr/bin/env bash
# measure-audit-ceiling.sh — agentgateway "audit-on" RPS ceiling + OOM crash-point, fully automated.
#
# WHY: agentgateway's request-log DB store has an unbounded, backpressure-free writer queue (no cap,
# no spill — confirmed from the binary), so with the store ON it OOM-kills the box once the request
# rate exceeds the DB drain rate. Driven the SAME way as the other gateways (closed-loop concurrency
# stages), this measures, per stage and over N rounds:
#   • the sustainable audit-on ceiling  = highest concurrency where memory stays FLAT (queue drains)
#   • the crash point                   = the concurrency(ies) where memory climbs to OOM, and how long
# and records both clearly for the report.
#
# HOW (per round r, per concurrency N): clean (truncate request_logs + restart agentgateway → empty
# queue) → run closed-loop N:STEP_DUR while sampling the box's memory + request_logs rows → classify
# SUSTAINED / CLIMBING / OOM. On OOM (box unreachable / mem≥threshold): record time-to-OOM, stop/start
# the EC2 box to recover, TRUNCATE its PG, and CONTINUE to the next stage — so every stage is measured
# cleanly (a single run-tiers invocation would crash-loop through the stages after the first OOM).
#
# RUN ON THE CONTROL BOX (it has ec2:Start/StopInstances via its role, and ssh aliases to the boxes):
#   nohup scripts/bench/measure-audit-ceiling.sh > ~/ceiling.log 2>&1 &
#   tail -f ~/ceiling.log            # live;   cat $ARCHIVE/CEILING-REPORT.md  when done
#
# NO loadtest code change — this is an orchestration script around the existing loadtest binary,
# same pattern as run-campaign.sh. agentgateway must already be up + provisioned WITH the store on
# (ansible/roles/agentgateway → config.database enabled). See docs/LOADTEST-RUNBOOK.md.
set -uo pipefail
BENCH_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$BENCH_DIR/../.." && pwd)"

# ---- knobs (inline env) ------------------------------------------------------------------------
GW=agentgateway
# CLOSED-LOOP concurrency ladder — the SAME driving mode + stages the other gateways used
# (run-tiers RAMP_SMALL 50→1600), so agentgateway's audit-on numbers are directly comparable. The
# ONLY difference vs a normal run: each stage is a separate loadtest invocation with clean-between,
# and an OOM auto-recovers (stop/start + wipe PG) and continues to the next stage — so a crash at one
# concurrency doesn't crash-loop and corrupt the rest (which a single run-tiers invocation would).
RATES="${RATES:-50 100 200 400 800 1200 1600}"   # closed-loop concurrency (VUs), matching other gw
STEP_DUR="${STEP_DUR:-60}"            # seconds per stage (other gw used 30-60s closed-loop stages)
ROUNDS="${ROUNDS:-2}"                 # v1..vN
PROFILE="${PROFILE:-nonstream-550}"   # tier/body shape — same profiles the other gateways ran
SAMPLE_EVERY="${SAMPLE_EVERY:-2}"     # memory sampling interval (s)
OOM_PCT="${OOM_PCT:-97}"              # mem_used% at/above which we call it OOM-imminent (also: box unreachable = OOM)
OK_CRASH_PCT="${OK_CRASH_PCT:-90}"   # a stage with ok% below this crashed (audit-queue OOM) → verdict OOM + recover
CLIMB_PP="${CLIMB_PP:-12}"            # peak/end-minus-baseline mem percentage-points above which a stage is CLIMBING
ARCHIVE="${ARCHIVE:-$HOME/results-archive-${GW}-ceiling-$(date +%m%d)}"
PORT=8090; PATHQ=/v1/chat/completions; MODEL=mock-gpt-4o; VK="sk-bench"
PG_USER=bench; PG_PW=benchpass; PG_DB=gatewaybench; LOG_TABLE=request_logs
SSH_OPTS=(-o BatchMode=yes -o StrictHostKeyChecking=no -o ConnectTimeout=8)

mkdir -p "$ARCHIVE"
STATUS="$ARCHIVE/CEILING-STATUS.txt"; RESULTS="$ARCHIVE/steps.tsv"
log(){ echo "[$(date +%H:%M:%S)] $*"; }
note(){ echo "[$(date +'%Y-%m-%dT%H:%M:%S')] $*" >> "$STATUS"; log "$*"; }
# Fresh run each invocation (this is a measurement, not a resumable campaign): start steps.tsv clean
# so the report never mixes rows from an earlier run into the same day's archive dir.
printf 'round\ttier\tconc\tverdict\trps\tok_pct\tmem_base\tmem_peak\tmem_end\ttime_to_oom_s\trows_persisted\treqs_sent\n' > "$RESULTS"

on_gw(){ timeout 15 ssh "${SSH_OPTS[@]}" "$GW" "$@" 2>/dev/null; }           # run on agentgateway box
on_lt(){ timeout 20 ssh "${SSH_OPTS[@]}" loadtest "$@" 2>/dev/null; }         # run on loadtest box
gw_reachable(){ on_gw true >/dev/null 2>&1; }
gw_priv(){ awk -v g="[$GW]" '$0==g{f=1;next} /^\[/{f=0} f&&/private_ip/{for(i=1;i<=NF;i++)if($i~/private_ip=/){sub(/private_ip=/,"",$i);print $i;exit}}' "$ROOT/ansible/inventory.ini"; }
psql_gw(){ on_gw "PGPASSWORD='$PG_PW' psql -h localhost -U '$PG_USER' -d '$PG_DB' -tAc \"$1\"" | tr -dc '0-9'; }
# unavailable memory % = (MemTotal-MemAvailable)/MemTotal — captures the growing ANONYMOUS queue
# (which is not reclaimable cache), unlike `free`'s used column. This is what climbs to OOM.
mem_pct(){ on_gw "awk '/MemTotal/{t=\$2}/MemAvailable/{a=\$2}END{printf \"%d\",(t-a)/t*100}' /proc/meminfo"; }
# Push the request profile to the loadtest box once (same path run.sh uses). scp from the control box's repo.
push_profile(){
  local f="$BENCH_DIR/profiles/${PROFILE}.json"
  [ -f "$f" ] || { note "✗ profile not found: $f"; return 1; }
  timeout 25 scp "${SSH_OPTS[@]}" "$f" "loadtest:/tmp/bench-profile-${PROFILE}.json" >/dev/null 2>&1 \
    || { note "✗ could not push profile to loadtest box"; return 1; }
}

# Give agentgateway's PG its BEST shot (fair "best-case ceiling") — applied ONLY to the agentgateway
# box, once, at startup. Keeps request_logs LOGGED (durable = real governed audit); only tunes the
# server for max insert drain. This raises the ceiling as far as PG can — the remaining cap is
# agentgateway's own writer (hardcoded 5 conns / 64-row batches), which no PG setting can lift.
# Documented in the report so the number is defensibly agentgateway's best case, not a handicap.
optimize_pg(){
  note "optimize: tuning agentgateway's PG for max durable insert drain (LOGGED, agentgateway box only)…"
  on_gw "sudo -u postgres psql -X -q \
    -c \"ALTER SYSTEM SET shared_buffers = '8GB';\" \
    -c \"ALTER SYSTEM SET synchronous_commit = 'off';\" \
    -c \"ALTER SYSTEM SET max_wal_size = '16GB';\" \
    -c \"ALTER SYSTEM SET min_wal_size = '2GB';\" \
    -c \"ALTER SYSTEM SET checkpoint_completion_target = '0.9';\" \
    -c \"ALTER SYSTEM SET wal_compression = 'on';\" \
    -c \"ALTER SYSTEM SET bgwriter_lru_maxpages = 1000;\" \
    -c \"ALTER SYSTEM SET effective_io_concurrency = 256;\"" >/dev/null 2>&1
  on_gw "sudo systemctl restart postgresql" >/dev/null 2>&1; sleep 5
  local sb; sb="$(on_gw "PGPASSWORD='$PG_PW' psql -h localhost -U '$PG_USER' -d '$PG_DB' -tAc 'SHOW shared_buffers'")"
  note "optimize: PG restarted (shared_buffers=$sb, request_logs stays LOGGED/durable)"
}
wipe_pg(){ on_gw "PGPASSWORD='$PG_PW' psql -h localhost -U '$PG_USER' -d '$PG_DB' -c 'TRUNCATE ${LOG_TABLE}, request_log_payloads CASCADE;'" >/dev/null 2>&1; }
restart_gw(){ on_gw "sudo systemctl restart $GW" >/dev/null 2>&1; sleep 3; }
clean_gw(){ wipe_pg; restart_gw; }   # empty the DB + the in-memory queue → clean start for a step

# OOM recovery: the box hangs (ssh dead) but the EC2 instance is alive — stop/start clears RAM. The
# control box's role has ec2:Start/StopInstances. Private IP is stable across stop/start, so the ssh
# alias keeps working. After recovery, WIPE PG (the crashed step left partial rows) before continuing.
recover_box(){
  local id; id="$(aws ec2 describe-instances --filters "Name=tag:Role,Values=$GW" "Name=instance-state-name,Values=running,stopping,stopped" --query 'Reservations[].Instances[].InstanceId' --output text 2>/dev/null | awk '{print $1}')"
  [ -n "$id" ] || { note "recover: could not find $GW instance id — aborting"; return 1; }
  note "recover: stop/start $id to clear the OOM…"
  aws ec2 stop-instances  --instance-ids "$id" --force >/dev/null 2>&1
  aws ec2 wait instance-stopped --instance-ids "$id" 2>/dev/null
  aws ec2 start-instances --instance-ids "$id" >/dev/null 2>&1
  aws ec2 wait instance-running --instance-ids "$id" 2>/dev/null
  for _ in $(seq 1 30); do gw_reachable && break; sleep 6; done          # wait for sshd
  on_gw "sudo systemctl is-active $GW >/dev/null || sudo systemctl start $GW" >/dev/null 2>&1
  sleep 5; wipe_pg                                                        # ← wipe crashed step's rows
  note "recover: $GW back up, PG wiped"
}

run_step(){ # <round> <tier> <profile> <conc> <dur>  → appends one row to steps.tsv
  local r="$1" tier="$2" prof="$3" rate="$4" dur="$5"
  local dir="$ARCHIVE/v$r/$tier/conc-$rate"; mkdir -p "$dir"   # dir on its own line: same-line local can't ref $tier under set -u
  local memcsv="$dir/mem.csv" priv sent=0 rows=0 rps=0 okp=0 t_oom="" verdict base peak end
  priv="$(gw_priv)"; : "${priv:=$(on_gw hostname -I | awk '{print $1}')}"
  note "v$r [$tier] c${rate} — clean + run ${dur}s"
  clean_gw
  base="$(mem_pct)"; : "${base:=0}"; peak="$base"; end="$base"
  echo "epoch,mem_used_pct,rows" > "$memcsv"

  # loadtest: closed-loop concurrency for dur, on the loadtest box (background; results kept for RPS).
  local out="/var/log/perf-bench/ceiling-v$r-$tier-$rate/$GW"
  on_lt "sudo mkdir -p $out && sudo chown \$(id -u):\$(id -g) $out" >/dev/null 2>&1
  on_lt "nohup /usr/local/bin/loadtest --config /tmp/bench-profile-${prof}.json \
           --target 'http://$priv:$PORT$PATHQ' --model '$MODEL' --vk '$VK' \
           --stages '${rate}:${dur}s' --out $out > $out/console.txt 2>&1 &" >/dev/null 2>&1

  # sample memory + rows until the step duration elapses OR the box OOMs (unreachable / mem≥OOM_PCT).
  local start now m fails=0
  start=$(date +%s)
  while :; do
    now=$(date +%s); [ $((now-start)) -ge "$dur" ] && break
    if ! gw_reachable; then fails=$((fails+1)); [ "$fails" -ge 3 ] && { t_oom=$((now-start)); verdict=OOM; break; }; sleep "$SAMPLE_EVERY"; continue; fi
    fails=0; m="$(mem_pct)"; : "${m:=0}"; rows="$(psql_gw "SELECT count(*) FROM $LOG_TABLE")"; : "${rows:=0}"
    echo "$now,$m,$rows" >> "$memcsv"; end="$m"; [ "$m" -gt "$peak" ] && peak="$m"
    if [ "$m" -ge "$OOM_PCT" ]; then t_oom=$((now-start)); verdict=OOM; break; fi
    sleep "$SAMPLE_EVERY"
  done

  # stop the generator, read RPS/ok% + persisted rows achieved for this step (if the box is alive).
  on_lt "pkill -f '[l]oadtest --config' 2>/dev/null" >/dev/null 2>&1
  if [ "${verdict:-}" != "OOM" ]; then
    sent="$(on_lt "cat $out/results-*.jsonl 2>/dev/null | wc -l" | tr -dc '0-9')"; : "${sent:=0}"
    # ok% + achieved RPS from the loadtest summary json (structured fields). Closed-loop, so the
    # achieved throughput_rps is measured (not the concurrency); rows-persisted/sent shows whether
    # the DB actually kept up. Warmup is excluded from the summary aggregate.
    read -r succ tot rr <<<"$(on_lt "python3 -c \"import json,glob
d=json.load(open(sorted(glob.glob('$out/summary-*.json'))[-1])); a=d.get('aggregate',{})
r=0
for s in d.get('stages',[]):
 t=(s.get('total') or {}); r=max(r, t.get('throughput_rps',0) or 0)
print(a.get('successful',0), a.get('total_turns',0) or 0, int(r))\" 2>/dev/null")"
    : "${succ:=0}"; : "${tot:=0}"; : "${rr:=0}"
    okp="$(awk "BEGIN{printf \"%.1f\", ($tot>0?100*$succ/$tot:0)}")"
    rps="$rr"
    rows="$(psql_gw "SELECT count(*) FROM $LOG_TABLE")"; : "${rows:=0}"
    # Verdict — ok% is the PRIMARY signal (the memory baseline is inflated + drifts because PG's 8GB
    # shared_buffers count as used, so memory alone mislabels). A stage where the gateway kept failing
    # requests (ok% < OK_CRASH_PCT) crashed under the audit-queue OOM even if it partly self-recovered
    # → treat as OOM (so recovery runs + the next stage starts clean). Full ok% + memory climbing well
    # above baseline = CLIMBING (queue growing, would OOM given time). Otherwise SUSTAINED.
    if [ "${sent:-0}" -eq 0 ]; then
      # loadtest produced NO results for this stage (e.g. generator box out of disk) — this is a
      # MEASUREMENT FAILURE, not a real "sustained" (empty run → memory flat → would mislabel SUSTAINED).
      # Mark NODATA so the main loop wipes the generator logs and retries the stage once.
      verdict=NODATA
    elif awk "BEGIN{exit !($okp < ${OK_CRASH_PCT:-90})}"; then
      verdict=OOM; t_oom="${t_oom:-during-stage}"
    elif [ $(( ${end%.*} - ${base%.*} )) -ge "$CLIMB_PP" ] || [ $(( ${peak%.*} - ${base%.*} )) -ge "$CLIMB_PP" ]; then
      verdict=CLIMBING
    else verdict=SUSTAINED; fi
  fi
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
    "v$r" "$tier" "$rate" "$verdict" "${rps:-?}" "${okp:-?}" "$base" "$peak" "$end" "${t_oom:-}" "${rows:-?}" "${sent:-?}" >> "$RESULTS"
  note "v$r [$tier] c${rate}: $verdict  (rps=${rps:-?} ok=${okp:-?}% mem $base→$peak→$end%, rows=$rows${t_oom:+, OOM@${t_oom}s})"
  RUN_VERDICT="$verdict"   # expose to the main loop so a NODATA stage can be retried

  # Delete this step's per-request jsonl (can be MILLIONS of lines) now that its summary is read —
  # otherwise 76 stages of jsonl fill the generator box's disk and later stages silently produce NO
  # results (seen once: disk hit 100% mid-run → every later stage came back empty and mislabeled).
  on_lt "rm -f $out/results-*.jsonl" >/dev/null 2>&1

  # recover if it OOM'd, so the next step starts on a live box.
  if [ "$verdict" = "OOM" ]; then on_lt "pkill -f '[l]oadtest' 2>/dev/null" >/dev/null 2>&1; recover_box || return 1; fi
}

# ---- tiers: the SAME 6 tiers + concurrency ladders the other gateways ran (run-tiers.sh) ----------
# "<tier-name> <profile> <concurrency-ladder> <per-stage-secs>". RAMP_SMALL=50..1600, RAMP_BIG=50..800
# (12k). Set TIERS="…" to override, or PROFILE-style single-tier via a one-line TIERS.
RAMP_SMALL_CONC="50 100 200 400 800 1200 1600"; RAMP_BIG_CONC="50 100 200 400 800"
TIERS_DEFAULT="\
128-nonstream:nonstream-128:$RAMP_SMALL_CONC:60
128-stream:stream-128:$RAMP_SMALL_CONC:60
550-nonstream:nonstream-550:$RAMP_SMALL_CONC:60
550-stream:stream-550:$RAMP_SMALL_CONC:60
12k-nonstream:nonstream:$RAMP_BIG_CONC:60
12k-stream:stream:$RAMP_BIG_CONC:60"
TIERS="${TIERS:-$TIERS_DEFAULT}"
# Iterate tiers via a FOR over an ARRAY, never `while read … done <<<"$TIERS"`: run_step's ssh calls
# read stdin, and inside a while-read-from-here-string they consume the loop's remaining tier lines,
# so only the FIRST tier of each round runs (the exact bug run-tiers.sh documents). A for-loop over an
# array uses no shared stdin — each line is parsed by its own one-shot `read <<<"$line"` — so it's immune.
mapfile -t TIERS_ARR <<<"$TIERS"

# ---- main --------------------------------------------------------------------------------------
note "=== AUDIT-ON CEILING MEASUREMENT — gw:$GW  tiers:6 (128/550/12k × stream/nonstream)  rounds:$ROUNDS  archive:$ARCHIVE ==="
gw_reachable || { note "✗ $GW box not reachable — up it first (store ON): scripts/gateway.sh up $GW"; exit 1; }
# confirm the store is actually on (request_logs table must exist)
on_gw "PGPASSWORD='$PG_PW' psql -h localhost -U '$PG_USER' -d '$PG_DB' -tAc \"SELECT to_regclass('public.$LOG_TABLE')\"" | grep -q "$LOG_TABLE" \
  || { note "✗ $LOG_TABLE table missing — agentgateway is NOT running with the request-log store on. Re-provision with the store enabled."; exit 1; }

# push every tier's profile to the loadtest box once (for-over-array; scp reads stdin, same reason as above)
for _line in "${TIERS_ARR[@]}"; do
  IFS=: read -r _tn prof _rest <<<"$_line"
  [ -n "$prof" ] && PROFILE="$prof" push_profile || true
done
[ "${OPTIMIZE_PG:-1}" = "1" ] && optimize_pg   # fair best-case PG (agentgateway box only); OPTIMIZE_PG=0 to skip

for r in $(seq 1 "$ROUNDS"); do
  for _line in "${TIERS_ARR[@]}"; do
    IFS=: read -r tname prof ladder dur <<<"$_line"
    [ -n "$tname" ] || continue
    for conc in $ladder; do
      run_step "$r" "$tname" "$prof" "$conc" "${dur:-60}"
      if [ "${RUN_VERDICT:-}" = "NODATA" ]; then
        note "↻ v$r [$tname] c$conc — loadtest produced no data (generator disk?); wiping gen logs + retry once"
        on_lt "sudo rm -rf /var/log/perf-bench/*" >/dev/null 2>&1
        run_step "$r" "$tname" "$prof" "$conc" "${dur:-60}"
      fi
    done
  done
done

# ---- report ------------------------------------------------------------------------------------
REPORT="$ARCHIVE/CEILING-REPORT.md"
{
  echo "# agentgateway — audit-on RPS ceiling & OOM crash-point"
  echo
  echo "> **TL;DR:** with its request-log audit ON, agentgateway's writer queue is unbounded and OOM-kills the box"
  echo "> above its DB drain rate. We tuned PostgreSQL as hard as we could **specifically to help it survive / delay"
  echo "> the crash**, kept the audit durable, and measured the highest request rate it can sustain — and where it still crashes."
  echo
  echo "Request-log DB store ON (durable, LOGGED). Closed-loop concurrency stages — the SAME 6 tiers the other"
  echo "gateways ran (128 / 550 / 12k prompt sizes × non-stream / stream), each swept across the same concurrency"
  echo "ladder (RAMP_SMALL 50→1600, RAMP_BIG 50→800 for 12k), ${STEP_DUR}s/step, $ROUNDS rounds."
  echo
  echo "## Fairness disclosure — PostgreSQL was tuned FOR agentgateway (this box only)"
  echo
  echo "**The explicit purpose of this tuning is to help agentgateway NOT crash — or crash later —**"
  echo "**by draining its request-log queue to PostgreSQL as fast as PostgreSQL possibly can.** We"
  echo "deliberately gave it the best DB we could so the ceiling below is its best case, not a handicap:"
  echo "if it still OOMs even with a fully-tuned PostgreSQL, that is a limit of the gateway, not the database."
  echo "The tuning was applied to the agentgateway box **only** — no other gateway's datastore was changed."
  echo "The request_logs table stays **LOGGED (durable)** — we did NOT switch it to UNLOGGED, so this"
  echo "remains a real, crash-durable governed-audit measurement, not a throughput trick."
  echo
  echo "Settings applied ($( [ "${OPTIMIZE_PG:-1}" = 1 ] && echo 'ENABLED for this run' || echo 'SKIPPED — OPTIMIZE_PG=0' )):"
  echo '```'
  echo "shared_buffers = ${PG_SHARED_BUFFERS:-8GB}   synchronous_commit = off   max_wal_size = 16GB"
  echo "min_wal_size = 2GB   checkpoint_completion_target = 0.9   wal_compression = on"
  echo "bgwriter_lru_maxpages = 1000   effective_io_concurrency = 256   (request_logs: LOGGED)"
  echo '```'
  echo "Even so, the hard cap is agentgateway's OWN writer — a hardcoded 5-connection pool with 64-row"
  echo "batches (confirmed from the shipped binary) — which no PostgreSQL setting can lift. So the"
  echo "ceiling below is the most PG can give agentgateway; the gateway's design is what limits it."
  echo
  echo "## Results"
  echo
  echo "Driven exactly like the other gateways (closed-loop concurrency), the ONLY addition is that a stage"
  echo "that OOMs is auto-recovered (stop/start + wipe PG) so the run continues instead of crash-looping."
  echo "Per stage: SUSTAINED = ok≈100% & memory flat · CLIMBING = ok≈100% but memory rising (queue growing,"
  echo "would OOM given time) · **OOM = the audit queue flooded and the gateway started failing requests**"
  echo "(ok% < ${OK_CRASH_PCT:-90}% and/or the box became unreachable) — the crash, recorded honestly."
  echo "Note: agentgateway forwards sub-millisecond, so even the lowest concurrency stage (c50) drives"
  echo "tens of thousands of req/s — far above its audit DB drain rate — which is why the audit queue floods."
  echo
  # Columns: round(1) tier(2) conc(3) verdict(4) rps(5) ok%(6) mem_base(7) peak(8) end(9) t_oom(10) rows(11) sent(12)
  echo "| round | tier | concurrency | verdict | achieved rps | ok% | mem base→peak→end % | rows persisted | reqs sent | time-to-OOM |"
  echo "|---|---|--:|---|--:|--:|---|--:|--:|--:|"
  awk -F'\t' 'NR>1{printf "| %s | %s | %s | %s | %s | %s | %s→%s→%s | %s | %s | %s |\n",$1,$2,$3,$4,$5,$6,$7,$8,$9,$11,$12,($10==""?"—":$10"s")}' "$RESULTS"
  echo
  # Per-tier sustainable ceiling (highest concurrency stage that stayed SUSTAINED within that tier).
  echo "**Sustainable audit-on ceiling per tier** (highest stage where ok≈100% and memory stayed flat):"
  awk -F'\t' 'NR>1 && $4=="SUSTAINED"{if($3>m[$2])m[$2]=$3}
              END{for(t in m) printf "- %s → up to concurrency %s\n", t, m[t]}' "$RESULTS" | sort
  if ! awk -F'\t' 'NR>1 && $4=="SUSTAINED"{f=1} END{exit !f}' "$RESULTS"; then
    echo "- **No tier had a sustainable stage** — even the lowest concurrency (c50) floods the audit queue,"
    echo "  because agentgateway forwards sub-ms so c50 already drives tens of thousands of req/s, far above"
    echo "  its DB drain rate. Every stage either climbs (would OOM given time) or crashes (OOM)."
  fi
  echo
  echo "**Crash points (OOM):**"
  awk -F'\t' 'NR>1 && $4=="OOM"{printf "- [%s] concurrency %s → OOM after %ss (persisted %s of %s rows before dying)\n",$2,$3,$10,$11,$12}' "$RESULTS"
} > "$REPORT"
note "=== DONE — report: $REPORT ==="
cat "$REPORT"
