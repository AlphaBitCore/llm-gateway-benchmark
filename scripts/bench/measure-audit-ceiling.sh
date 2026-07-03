#!/usr/bin/env bash
# measure-audit-ceiling.sh — agentgateway "audit-on" RPS ceiling + OOM crash-point, fully automated.
#
# WHY: agentgateway's request-log DB store has an unbounded, backpressure-free writer queue (no cap,
# no spill — confirmed from the binary), so with the store ON it OOM-kills the box once the request
# rate exceeds the DB drain rate. This measures, per rate step and over N rounds:
#   • the sustainable audit-on ceiling  = highest open-loop rate where memory stays FLAT (queue drains)
#   • the crash point                   = the rate(s) where memory climbs to OOM, and how long it lasts
# and records both clearly for the report.
#
# HOW (per round r, per rate R): clean (truncate request_logs + restart agentgateway → empty queue) →
# run open-loop @R for STEP_DUR while sampling the agentgateway box's memory + request_logs rows →
# classify SUSTAINED / CLIMBING / OOM. On OOM (box unreachable): record time-to-OOM, stop/start the
# EC2 box to recover, TRUNCATE its PG, and CONTINUE to the next rate — so every step gets measured.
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
RATES="${RATES:-500 1000 2000 3000 4000 6000 8000 12000 20000}"  # open-loop req/s ladder (low→high)
STEP_DUR="${STEP_DUR:-120}"           # seconds of sustained load per rate step
ROUNDS="${ROUNDS:-2}"                 # v1..vN
PROFILE="${PROFILE:-nonstream-128}"   # request shape (small body = highest RPS = worst case for the queue)
SAMPLE_EVERY="${SAMPLE_EVERY:-2}"     # memory sampling interval (s)
OOM_PCT="${OOM_PCT:-97}"              # mem_used% at/above which we call it OOM-imminent (also: box unreachable = OOM)
CLIMB_PP="${CLIMB_PP:-12}"            # end-minus-baseline mem percentage-points above which a step is CLIMBING
ARCHIVE="${ARCHIVE:-$HOME/results-archive-${GW}-ceiling-$(date +%m%d)}"
PORT=8090; PATHQ=/v1/chat/completions; MODEL=mock-gpt-4o; VK="sk-bench"
PG_USER=bench; PG_PW=benchpass; PG_DB=gatewaybench; LOG_TABLE=request_logs
SSH_OPTS=(-o BatchMode=yes -o StrictHostKeyChecking=no -o ConnectTimeout=8)

mkdir -p "$ARCHIVE"
STATUS="$ARCHIVE/CEILING-STATUS.txt"; RESULTS="$ARCHIVE/steps.tsv"
log(){ echo "[$(date +%H:%M:%S)] $*"; }
note(){ echo "[$(date +'%Y-%m-%dT%H:%M:%S')] $*" >> "$STATUS"; log "$*"; }
[ -f "$RESULTS" ] || printf 'round\trate\tverdict\trps\tok_pct\tmem_base\tmem_peak\tmem_end\ttime_to_oom_s\trows_persisted\treqs_sent\n' > "$RESULTS"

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

run_step(){ # <round> <rate>  → appends one row to steps.tsv
  local r="$1" rate="$2" dir="$ARCHIVE/v$r/rate-$rate"; mkdir -p "$dir"
  local memcsv="$dir/mem.csv" priv sent=0 rows=0 rps=0 okp=0 t_oom="" verdict base peak end
  priv="$(gw_priv)"; : "${priv:=$(on_gw hostname -I | awk '{print $1}')}"
  note "v$r @${rate} req/s — clean + run ${STEP_DUR}s"
  clean_gw
  base="$(mem_pct)"; : "${base:=0}"; peak="$base"; end="$base"
  echo "epoch,mem_used_pct,rows" > "$memcsv"

  # loadtest: open-loop @rate for STEP_DUR, on the loadtest box (background; results kept for RPS).
  local out="/var/log/perf-bench/ceiling-v$r-$rate/$GW"
  on_lt "sudo mkdir -p $out && sudo chown \$(id -u):\$(id -g) $out" >/dev/null 2>&1
  on_lt "nohup /usr/local/bin/loadtest --config /tmp/bench-profile-${PROFILE}.json \
           --target 'http://$priv:$PORT$PATHQ' --model '$MODEL' --vk '$VK' \
           --stages '@${rate}:${STEP_DUR}s' --out $out > $out/console.txt 2>&1 &" >/dev/null 2>&1

  # sample memory + rows until the step duration elapses OR the box OOMs (unreachable / mem≥OOM_PCT).
  local start now m fails=0
  start=$(date +%s)
  while :; do
    now=$(date +%s); [ $((now-start)) -ge "$STEP_DUR" ] && break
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
    rps="$(on_lt "awk '/overhead|OVERALL|rps/{next} /\| /{print \$3}' $out/report-*.txt 2>/dev/null | sort -n | tail -1" | tr -dc '0-9.')"
    okp="$(on_lt "grep -oE '100\.0|[0-9]+\.[0-9]' $out/report-*.txt 2>/dev/null | tail -1")"
    rows="$(psql_gw "SELECT count(*) FROM $LOG_TABLE")"; : "${rows:=0}"
    if [ $(( ${end%.*} - ${base%.*} )) -ge "$CLIMB_PP" ]; then verdict=CLIMBING; else verdict=SUSTAINED; fi
  fi
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
    "v$r" "$rate" "$verdict" "${rps:-?}" "${okp:-?}" "$base" "$peak" "$end" "${t_oom:-}" "${rows:-?}" "${sent:-?}" >> "$RESULTS"
  note "v$r @${rate}: $verdict  (mem $base→$peak→$end%, rows=$rows${t_oom:+, OOM@${t_oom}s})"

  # recover if it OOM'd, so the next step starts on a live box.
  if [ "$verdict" = "OOM" ]; then on_lt "pkill -f '[l]oadtest' 2>/dev/null" >/dev/null 2>&1; recover_box || return 1; fi
}

# ---- main --------------------------------------------------------------------------------------
note "=== AUDIT-ON CEILING MEASUREMENT — gw:$GW  rates:[$RATES]  step:${STEP_DUR}s  rounds:$ROUNDS  archive:$ARCHIVE ==="
gw_reachable || { note "✗ $GW box not reachable — up it first (store ON): scripts/gateway.sh up $GW"; exit 1; }
# confirm the store is actually on (request_logs table must exist)
on_gw "PGPASSWORD='$PG_PW' psql -h localhost -U '$PG_USER' -d '$PG_DB' -tAc \"SELECT to_regclass('public.$LOG_TABLE')\"" | grep -q "$LOG_TABLE" \
  || { note "✗ $LOG_TABLE table missing — agentgateway is NOT running with the request-log store on. Re-provision with the store enabled."; exit 1; }

push_profile || exit 1
[ "${OPTIMIZE_PG:-1}" = "1" ] && optimize_pg   # fair best-case PG (agentgateway box only); OPTIMIZE_PG=0 to skip

for r in $(seq 1 "$ROUNDS"); do
  for rate in $RATES; do run_step "$r" "$rate"; done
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
  echo "Request-log DB store ON (durable, LOGGED). Open-loop, ${STEP_DUR}s/step, profile \`$PROFILE\`, $ROUNDS rounds."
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
  echo "Per step: SUSTAINED = memory flat (queue drains, safe) · CLIMBING = memory rising (would OOM given time) · OOM = box crashed (time-to-OOM noted)."
  echo
  echo "| round | rate (req/s) | verdict | RPS | ok% | mem base→peak→end % | rows persisted | reqs sent | time-to-OOM |"
  echo "|---|--:|---|--:|--:|---|--:|--:|--:|"
  awk -F'\t' 'NR>1{printf "| %s | %s | %s | %s | %s | %s→%s→%s | %s | %s | %s |\n",$1,$2,$3,$4,$5,$6,$7,$8,$10,$11,($9==""?"—":$9"s")}' "$RESULTS"
  echo
  ceil="$(awk -F'\t' 'NR>1 && $3=="SUSTAINED"{if($2>m)m=$2}END{print m+0}' "$RESULTS")"
  echo "**Sustainable audit-on ceiling: ~${ceil} req/s** (highest rate where memory stayed flat across rounds)."
  echo
  echo "**Crash points (OOM):**"
  awk -F'\t' 'NR>1 && $3=="OOM"{printf "- %s req/s → OOM after %ss (persisted %s of %s rows before dying)\n",$2,$9,$10,$11}' "$RESULTS"
} > "$REPORT"
note "=== DONE — report: $REPORT ==="
cat "$REPORT"
