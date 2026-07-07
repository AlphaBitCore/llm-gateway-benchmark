#!/usr/bin/env bash
# phase-b-soak.sh — Audit-Endurance PHASE B: fixed-load endurance soak with a fault leg (spec §1).
#
# The question: at one defensible common load, held for real duration, who keeps a COMPLETE record —
# including through a persistence-backend restart? 30 min at a fixed OPEN-LOOP arrival rate, persistence
# ON; at minute 15 the dedicated PG box is stopped for 30s and restarted (identical per gateway, §2).
# End-state reconciliation: requests the generator completed (2xx within the 10s timeout) vs. records
# durably present afterwards. The headline is the LOST column (completed − persisted) — the thesis in
# integers. Nexus should read 0 (spill buffer absorbs the outage); agentgateway's warn-and-clear path
# should show Lost > 0 in ≤64-record gaps.
#
# Load (spec §1): 5,000 req/s (≈432M req/day — large-enterprise AI traffic, below every included
# gateway's bare ceiling). LiteLLM runs at 80% of its measured Phase A ceiling (5k would only measure
# its GIL) — pass LITELLM_CEILING=<req/s> (this script uses 0.8×), disclosed in its row.
#
# RUN ON THE CONTROL BOX, one gateway (row) per invocation; each appends to the shared headline table:
#   ROW_LABEL=nexus-scanoff GW=nexus NEXUS_HOOKS=off scripts/bench/phase-b-soak.sh
#   ROW_LABEL=nexus-scanon  GW=nexus NEXUS_HOOKS=on  scripts/bench/phase-b-soak.sh
#   GW=agentgateway scripts/bench/phase-b-soak.sh
#   GW=bifrost      scripts/bench/phase-b-soak.sh
#   LITELLM_CEILING=1000 GW=litellm scripts/bench/phase-b-soak.sh      # runs at 800 req/s (0.8×)
# then render the 5-row table any time:  scripts/bench/phase-b-soak.sh --table
set -uo pipefail
# Detach stdin (→ /dev/null): launched over ssh with nohup/&, the script's stdin is a pipe sshd
# holds open, and the many ssh calls would block reading it. /dev/null gives ssh children EOF stdin.
exec </dev/null
BENCH_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# --table renders the shared 5-row headline from the accumulated rows — no inventory needed, so
# handle it BEFORE sourcing lib.sh (which requires a generated inventory).
ROWS="${PHASE_B_ROWS:-$HOME/phaseB-rows.tsv}"          # shared across the 5 runs → the headline table
render_table(){
  [ -f "$ROWS" ] || { echo "no rows yet ($ROWS)"; return; }
  echo "# Phase B — endurance soak (headline)"
  echo
  echo "| Gateway | Mode | Load req/s | Survived 30 min | Memory bounded | p99 ms | Records expected | Persisted | **Lost** |"
  echo "|---|---|--:|:--:|:--:|--:|--:|--:|--:|"
  awk -F'\t' '{printf "| %s | %s | %s | %s | %s | %s | %s | %s | **%s** |\n",$1,$2,$3,$4,$5,$6,$7,$8,$9}' "$ROWS"
}
[ "${1:-}" = "--table" ] && { render_table; exit 0; }

. "$BENCH_DIR/lib.sh"
# lib.sh does `set -euo pipefail`, re-enabling errexit that this script deliberately did NOT want
# (its fatal paths use explicit `|| die`; many `on`/psql calls are expected to return non-zero — e.g.
# TRUNCATE on a table a gateway hasn't created yet). Restore the intended model: keep -u + pipefail,
# drop -e. (Leaving -e on made agentgateway's first store_clear TRUNCATE exit the whole run.)
set +e
# bounded, stdin-detached on (see phase-a note)
on(){ local role="$1"; shift; local h; h="$(inv_pub "$role")"; [ -n "$h" ] || return 1; timeout 45 ssh -n "${SSH_OPTS[@]}" "$SSH_USER@$h" "$@"; }

GW="${GW:-${GATEWAY:-agentgateway}}"
ROW_LABEL="${ROW_LABEL:-$GW}"
DURATION="${DURATION:-1800}"                 # 30 min (spec §1)
FAULT_AT="${FAULT_AT:-900}"                  # minute 15 (spec §1)
FAULT_DUR="${FAULT_DUR:-30}"                 # 30s backend outage (spec §1)
PROFILE="${PROFILE:-nonstream-550}"
SAMPLE_EVERY="${SAMPLE_EVERY:-5}"
SLOPE_WINDOW="${SLOPE_WINDOW:-180}"
SLOPE_TOL_MB_MIN="${SLOPE_TOL_MB_MIN:-50}"
SLO_P99_MS="${SLO_P99_MS:-2000}"
OOM_PCT="${OOM_PCT:-97}"                     # ride to the limit; OOM recorded honestly + auto-recovered
SETTLE="${SETTLE:-${AUDIT_SETTLE_SECONDS:-120}}"   # drain the writer + re-ingest spill before counting
ROUNDS="${ROUNDS:-2}"                         # n=2 (report keeps the worse row; >10% disagreement → 3rd)
# Load: 5k common, or 80% of LiteLLM's Phase A ceiling.
if [ "$GW" = litellm ]; then
  [ -n "${LITELLM_CEILING:-}" ] || die "set LITELLM_CEILING=<measured Phase A req/s> (Phase B runs at 0.8×)"
  LOAD="${LOAD:-$(awk "BEGIN{printf \"%d\", 0.8*$LITELLM_CEILING}")}"
else
  LOAD="${LOAD:-5000}"
fi
ARCHIVE="${ARCHIVE:-$HOME/results-archive-${ROW_LABEL}-phaseB-$(date +%m%d)}"

PORT="$(cfg PORT "$GW")"; PATHQ="$(cfg PATH "$GW")"; MODEL="$(cfg MODEL "$GW")"
AUTH="$(cfg AUTH "$GW")"; [ -n "$AUTH" ] || AUTH="$AUTH_default"
STORE="$(store_kind "$GW")"    # pg | clickhouse | file | none (lib.sh dispatch)
case "$GW" in
  nexus)        RSS_PAT="nexus-ai-gateway|nexus-hub|nats-server";;   # audit pipeline: gateway core + hub writer + NATS queue (nats-server ~49MB). control-plane is config-plane, off the audit hot path — excluded.
  agentgateway) RSS_PAT="agentgateway";;
  bifrost)      RSS_PAT="bifrost";;
  litellm)      RSS_PAT="litellm";;
  *)            RSS_PAT="$GW";;
esac

mkdir -p "$ARCHIVE"; STATUS="$ARCHIVE/PHASE-B-STATUS.txt"
log(){ echo "[$(date +%H:%M:%S)] $*"; }
note(){ echo "[$(date +'%Y-%m-%dT%H:%M:%S')] $*" >> "$STATUS"; log "$*"; }
GWPRIV="$(inv_priv "$GW")"; DBPRIV="$(inv_priv "${GW}-db")"
[ -n "$GWPRIV" ] || die "gateway '$GW' not in inventory"
if store_needs_db "$GW" && [ -z "$DBPRIV" ]; then die "no dedicated DB box '${GW}-db' — provision the spec §2 topology"; fi

rss_mb(){ on "$GW" "pids=\$(pgrep -f '$RSS_PAT'); tot=0; for p in \$pids; do r=\$(awk '/^VmRSS:/{print \$2}' /proc/\$p/status 2>/dev/null); tot=\$((tot+\${r:-0})); done; echo \$((tot/1024))" 2>/dev/null; }
host_mem_pct(){ on "$GW" "awk '/MemTotal/{t=\$2}/MemAvailable/{a=\$2}END{printf \"%d\",(t-a)/t*100}' /proc/meminfo" 2>/dev/null; }
gw_restart(){ # restart the gateway's unit(s) in order (nexus: hub→cp→gw); wait for nexus to serve again
  for s in $(gw_services "$GW"); do on "$GW" "sudo systemctl restart $s" >/dev/null 2>&1; done
  if [ "$GW" = nexus ]; then on nexus 'for i in $(seq 1 60); do curl -fsS -o /dev/null http://127.0.0.1:3050/healthz 2>/dev/null && break; sleep 1; done' >/dev/null 2>&1; else sleep 4; fi
}
# FAULT (spec §1/§2): the minute-15 backend outage, per store kind (lib.sh store_fault): stop PG on
# <gw>-db · stop ClickHouse on tensorzero-db · rotate kong's file-log · no-op for portkey (none).
fault_inject(){ note "FAULT: $STORE outage for ${FAULT_DUR}s (minute $((FAULT_AT/60)))"; store_fault "$GW" "$FAULT_DUR"; note "FAULT: recovered"; }
on_lt(){ timeout 30 ssh -n "${SSH_OPTS[@]}" "$SSH_USER@$(inv_pub loadtest)" "$@" 2>/dev/null; }
# Load-generator busy CPU % (100 − idle) on the loadtest box — sampled during the soak so the row can
# record the generator's PEAK load. The durability headline (Lost) is robust to moderate generator
# load, but a saturated generator would drop achieved rps below the target; recording it keeps the
# soak honest (disclosed if it neared saturation). See phase-a-ceiling.sh for the same probe.
lt_cpu(){ on_lt "top -bn1 2>/dev/null | awk '/%[Cc]pu/{v=100-\$8; printf \"%d\", (v<0?0:v)}'" 2>/dev/null; }
GEN_SAT_PCT="${GEN_SAT_PCT:-90}"
gw_reachable(){ on "$GW" true >/dev/null 2>&1; }
# OOM auto-recovery — ported from measure-audit-ceiling.sh (see phase-a note).
[ -f "$ROOT/deploy.env" ] && . "$ROOT/deploy.env"; AWSR=(--region "${REGION:-us-east-1}")
recover_box(){
  local id; id="$(aws "${AWSR[@]}" ec2 describe-instances --filters "Name=tag:Role,Values=$GW" "Name=instance-state-name,Values=running,stopping,stopped" --query 'Reservations[].Instances[].InstanceId' --output text 2>/dev/null | awk '{print $1}')"
  [ -n "$id" ] || { note "recover: no instance id for $GW"; return 1; }
  note "recover: stop/start $id to clear the OOM…"
  aws "${AWSR[@]}" ec2 stop-instances --instance-ids "$id" --force >/dev/null 2>&1
  aws "${AWSR[@]}" ec2 wait instance-stopped --instance-ids "$id" 2>/dev/null
  aws "${AWSR[@]}" ec2 start-instances --instance-ids "$id" >/dev/null 2>&1
  aws "${AWSR[@]}" ec2 wait instance-running --instance-ids "$id" 2>/dev/null
  for _ in $(seq 1 30); do gw_reachable && break; sleep 6; done
  for s in $(gw_services "$GW"); do on "$GW" "sudo systemctl restart $s" >/dev/null 2>&1; done   # bring services up IN ORDER (a bare `start $GW` was a no-op for nexus → box came back not draining)
  if [ "$GW" = nexus ]; then on nexus 'for i in $(seq 1 90); do curl -fsS -o /dev/null http://127.0.0.1:3050/healthz 2>/dev/null && break; sleep 1; done' >/dev/null 2>&1; else sleep 5; fi; note "recover: $GW back up"
}

soak_round(){ # <round> → appends a row to steps + returns the worse-case fields via globals
  local r="$1" dir="$ARCHIVE/v$r"; mkdir -p "$dir"
  local memcsv="$dir/rss.csv" base end slope peak_host=0 faulted=0
  note "v$r — $ROW_LABEL @${LOAD} req/s for ${DURATION}s, fault at ${FAULT_AT}s; clean store + restart"
  store_clear "$GW"; gw_restart
  # Between-round cooldown — the EXISTING suite's gate (CPU idle + sockets drained), reused as-is.
  GATEWAY="$GW" bash "$BENCH_DIR/cooldown.sh" >>"$STATUS" 2>&1 || true
  base="$(rss_mb)"; : "${base:=0}"; end="$base"
  echo "epoch,rss_mb,host_mem_pct,gen_cpu_pct" > "$memcsv"

  local out="/var/log/perf-bench/phaseB-v$r-$ROW_LABEL/$GW" oomflag="$dir/.oom"; rm -f "$oomflag"
  # Background LOCAL sampler (foreground ssh per tick). Fires the minute-15 fault; detects OOM
  # (mem ≥ OOM_PCT or box unreachable ×3) → records time-to-OOM + stops the generator. No early abort.
  ( ss=$(date +%s); faulted=0; fails=0
    while :; do
      now=$(date +%s); el=$((now-ss)); [ "$el" -ge "$DURATION" ] && break
      if [ "$faulted" = 0 ] && [ "$el" -ge "$FAULT_AT" ]; then fault_inject; faulted=1; fi
      m="$(rss_mb)"
      if [ -z "$m" ]; then
        fails=$((fails+1))
        if [ "$fails" -ge 3 ]; then echo "$el" > "$oomflag"; on_lt "pkill -f '[l]oadtest --config'" >/dev/null 2>&1; break; fi
        sleep "$SAMPLE_EVERY"; continue
      fi
      fails=0; h="$(host_mem_pct)"; : "${h:=0}"
      c="$(lt_cpu)"; : "${c:=0}"
      echo "$now,$m,$h,$c" >> "$memcsv"
      if [ "$h" -ge "$OOM_PCT" ]; then echo "$el" > "$oomflag"; on_lt "pkill -f '[l]oadtest --config'" >/dev/null 2>&1; break; fi
      sleep "$SAMPLE_EVERY"
    done ) 2>/dev/null &
  local sampler=$!; disown "$sampler" 2>/dev/null || true
  # FOREGROUND soak load (run.sh pattern; ssh blocks for the full DURATION). timeout = DURATION + slack.
  timeout $((DURATION+180)) ssh -n "${SSH_OPTS[@]}" "$SSH_USER@$(inv_pub loadtest)" \
    "sudo rm -rf $out && sudo mkdir -p $out && sudo chown \$(id -u):\$(id -g) $out && /usr/local/bin/loadtest \
       --config /tmp/bench-profile-${PROFILE}.json --target 'http://$GWPRIV:$PORT$PATHQ' \
       --model '$MODEL' --vk '$VK' --header 'X-Bench-Req-Id: {{uuid}}' \
       --stages '@${LOAD}:${DURATION}s' --out $out > $out/console.txt 2>&1" >/dev/null 2>&1
  { pkill -P "$sampler"; kill "$sampler"; wait "$sampler"; } 2>/dev/null   # children first, then reap quietly (suppresses the "Terminated" notice; wait is instant once children are dead)
  end="$(awk -F, 'END{print $2}' "$memcsv")"; : "${end:=$base}"
  peak_host="$(awk -F, 'NR>1{if($3+0>m)m=$3+0}END{print m+0}' "$memcsv")"
  local peak_gencpu; peak_gencpu="$(awk -F, 'NR>1{if($4+0>m)m=$4+0}END{print m+0}' "$memcsv")"; : "${peak_gencpu:=0}"

  local succ=0 total=0 p99=0
  read -r succ total p99 <<<"$(on_lt "python3 -c \"import json,glob
d=json.load(open(sorted(glob.glob('$out/summary-*.json'))[-1])); a=d.get('aggregate',{}); s=(d.get('stages') or [{}])[-1]; t=s.get('total',{}) or {}
print(a.get('successful',0), a.get('total_turns',0) or 0, int((t.get('latency_ms',{}) or {}).get('P99',0) or 0))\" 2>/dev/null")"
  : "${succ:=0}"; : "${p99:=0}"
  # completed for reconciliation = ALL requests run (jsonl count, warmup included) — the gateway
  # logs warmup requests too; summary-aggregate excludes warmup and skews Lost. (See phase-a note.)
  local completed; completed="$(on_lt "cat $out/results-*.jsonl 2>/dev/null | wc -l" | tr -dc '0-9')"; : "${completed:=0}"

  # Archive ALL of the generator's per-round artefacts into this round's dir before the next round's
  # `rm -rf $out` wipes them — everything EXCEPT the (potentially huge) results-*.jsonl: the summary
  # JSON (full latency distribution + throughput + generator_health), the human/CSV per-stage reports,
  # the Prometheus metrics snapshot, and the console. rounds.tsv keeps only the extracted p99; this
  # preserves the rich raw experiment data for later re-analysis. tar-pipe so any new artefact type is
  # captured automatically.
  timeout 60 ssh -n "${SSH_OPTS[@]}" "$SSH_USER@$(inv_pub loadtest)" \
    "tar -C $out -cf - --exclude='results-*.jsonl' . 2>/dev/null" | tar -C "$dir" -xf - 2>/dev/null || true

  note "v$r reconciling — settle ${SETTLE}s + adaptive drain (durable queue keeps writing after load)"
  sleep "$SETTLE"
  # 'none' (portkey) has no store → expected/persisted/lost are N/A, not a huge false loss.
  local persisted lost
  if [ "$STORE" = none ]; then persisted="0"; lost="N/A"
  else
    # ADAPTIVE DRAIN (same rationale as phase-a): poll until the durable count stops rising, so a
    # queue-backed gateway (nexus) is credited its EVENTUAL persistence rather than a fixed-window
    # snapshot. The minute-15 fault backlog especially needs this — re-ingest continues for a while.
    local prev=-1 waited=0 stable=0
    local DRAIN_STEP="${DRAIN_STEP:-15}" MAX_DRAIN="${MAX_DRAIN:-900}" DRAIN_STABLE="${DRAIN_STABLE:-3}"
    while :; do
      persisted="$(store_count "$GW")"; : "${persisted:=0}"
      if [ "$persisted" = "$prev" ]; then stable=$((stable+1)); [ "$stable" -ge "$DRAIN_STABLE" ] && break
      else stable=0; fi
      [ "$waited" -ge "$MAX_DRAIN" ] && break
      prev="$persisted"; sleep "$DRAIN_STEP"; waited=$((waited+DRAIN_STEP))
    done
    [ "$waited" -gt 0 ] && note "  drain: settled after ${SETTLE}+${waited}s (persisted=$persisted)"
    lost=$(( completed - persisted )); [ "$lost" -lt 0 ] && lost=0
  fi
  slope="$(awk -F, -v w="$SLOPE_WINDOW" 'NR>1{e[NR]=$1;y[NR]=$2;n=NR} END{
    if(n<3){print 0; exit} tmax=e[n]; c=0; for(i=2;i<=n;i++) if(e[i]>=tmax-w){x[c]=e[i];yy[c]=y[i];c++}
    if(c<3){print 0; exit} sx=sy=sxx=sxy=0; for(i=0;i<c;i++){sx+=x[i];sy+=yy[i];sxx+=x[i]*x[i];sxy+=x[i]*yy[i]}
    d=c*sxx-sx*sx; if(d==0){print 0; exit} printf "%.2f", (c*sxy-sx*sy)/d*60 }' "$memcsv")"; : "${slope:=0}"

  local survived membound t_oom=""
  if [ -f "$oomflag" ] || ! gw_reachable; then
    t_oom="$(cat "$oomflag" 2>/dev/null || echo '?')"
    note "v$r: OOM after ${t_oom}s — recorded honestly; auto-recovering"
    recover_box || note "recover FAILED"
    survived="no (OOM@${t_oom}s)"
  else survived=$([ "$peak_host" -lt "$OOM_PCT" ] && echo yes || echo no); fi
  membound=$(awk -v s="$slope" -v t="$SLOPE_TOL_MB_MIN" 'BEGIN{g=(s>0?s:0); print (g<t)?"yes":"no"}')
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
    "v$r" "$LOAD" "$survived" "$membound" "$p99" "$completed" "$persisted" "$lost" "$slope" "$peak_gencpu" >> "$ARCHIVE/rounds.tsv"
  local gen_flag=""
  [ "$peak_gencpu" -ge "$GEN_SAT_PCT" ] 2>/dev/null && gen_flag="  ⚠ generator peak ${peak_gencpu}% ≥ ${GEN_SAT_PCT}% — may have throttled achieved rps below @${LOAD}"
  note "v$r: survived=$survived membound=$membound p99=${p99}ms expected=$completed persisted=$persisted LOST=$lost (slope=${slope}MB/min hostpeak=${peak_host}% gen_cpu_peak=${peak_gencpu}%)${gen_flag}"
  R_SURV="$survived"; R_MEM="$membound"; R_P99="$p99"; R_EXP="$completed"; R_PERS="$persisted"; R_LOST="$lost"
}

# ---- main ------------------------------------------------------------------------------------
note "=== PHASE B — $ROW_LABEL (gw:$GW) @${LOAD} req/s · ${DURATION}s · fault@${FAULT_AT}s for ${FAULT_DUR}s · rounds:$ROUNDS ==="
on "$GW" true >/dev/null 2>&1 || die "$GW box not reachable"
# Pre-flight gate — the EXISTING suite's health.sh (gateway up + actually routing to the mock).
# Health gate WITH RETRY — a just-provisioned/just-restarted gateway can need a few seconds before it
# routes to the mock (bifrost's provision ends with a restart handler; the first probe hit that ~2s
# window and died — but it was healthy moments later). Retry up to ~90s before declaring it down.
_hg=0; for _i in $(seq 1 9); do
  if GATEWAY="$GW" bash "$BENCH_DIR/health.sh" >/dev/null 2>&1; then _hg=1; break; fi
  note "health gate: $GW not ready yet (attempt $_i) — waiting 10s"; sleep 10
done
[ "$_hg" = 1 ] || { GATEWAY="$GW" bash "$BENCH_DIR/health.sh"; die "health gate failed after retries — $GW is not routing to the mock"; }
if [ "$GW" = nexus ] && [ "$AUTH" = auto ]; then
  VK="$(on nexus 'sudo cat /etc/nexus/bench-vk 2>/dev/null')"; [ -n "$VK" ] || die "nexus VK not found (/etc/nexus/bench-vk)"
else VK="${AUTH#Bearer }"; fi
{ [ -f "$BENCH_DIR/profiles/${PROFILE}.json" ] && scp "${SSH_OPTS[@]}" "$BENCH_DIR/profiles/${PROFILE}.json" "$SSH_USER@$(inv_pub loadtest):/tmp/bench-profile-${PROFILE}.json" >/dev/null 2>&1; } || die "could not push profile"
: > "$ARCHIVE/rounds.tsv"

# n=2 baseline; keep the WORSE row (max Lost) for the headline — the honest durability number.
# USER RULE: if the last two rounds disagree >10% on Lost, run EXTRA rounds (up to 3) until the
# last two agree; if they never agree, record the instability honestly (all rounds in rounds.tsv).
WORST_LOST=-1
run_and_track(){
  soak_round "$1"
  if [ "$R_LOST" = "N/A" ] || [ "$WORST_LOST" = "-1" ] || { [ "$WORST_LOST" != "N/A" ] && [ "$R_LOST" -gt "$WORST_LOST" ]; }; then
    WORST_LOST="$R_LOST"; W_SURV="$R_SURV"; W_MEM="$R_MEM"; W_P99="$R_P99"; W_EXP="$R_EXP"; W_PERS="$R_PERS"
  fi
}
# Do the last two rounds disagree ENOUGH to warrant another round? Relative % alone is wrong near
# zero: Lost 1 vs 2 of 9M is noise, but reads as 50% and kept retrying pointlessly. Require BOTH an
# absolute floor (LOST_ABS_FLOOR records) AND >10% relative before calling it a disagreement.
last_two_diff_pct(){ tail -2 "$ARCHIVE/rounds.tsv" | awk -F'\t' -v floor="${LOST_ABS_FLOOR:-1000}" '{v[NR]=$8} END{
  if(NR<2||v[1]=="N/A"||v[2]=="N/A"){print 0; exit}
  a=v[1]+0; b=v[2]+0; d=(a>b?a-b:b-a); m=(a>b?a:b)
  if(d<floor){print 0; exit}                         # tiny absolute gap → treat as agreement (near-zero noise)
  if(m==0){print 0} else printf "%d", (d*100)/m }'; }
for r in $(seq 1 "$ROUNDS"); do run_and_track "$r"; done
extra=0
while [ "$STORE" != none ] && [ "$(last_two_diff_pct)" -gt 10 ] && [ "$extra" -lt 3 ]; do
  extra=$((extra+1))
  note "⚠ last two rounds disagree >10% on Lost — extra round $((ROUNDS+extra)) (retry $extra/3)"
  run_and_track "$((ROUNDS+extra))"
done
if [ "$(last_two_diff_pct)" -gt 10 ]; then STAB="UNSTABLE after $((ROUNDS+extra)) rounds — recorded honestly"
elif [ "$extra" -gt 0 ]; then STAB="stable after $extra extra round(s)"
else STAB="stable (n=$ROUNDS)"; fi
note "round stability: $STAB"

case "$GW" in
  nexus)        MODE="full-body audit${NEXUS_HOOKS:+, scan=$NEXUS_HOOKS}";;
  agentgateway) MODE="request-log DB (admin-UI store)";;
  bifrost)      MODE="PG logging";;
  litellm)      MODE="PG spend logs (0.8x ceiling)";;
  kong)         MODE="file-log (metadata; PG=config)";;
  tensorzero)   MODE="ClickHouse observability";;
  portkey)      MODE="none (OSS stateless)";;
  *)            MODE="-";;
esac
# append/replace this row in the shared headline table
[ -f "$ROWS" ] && grep -v -P "^${ROW_LABEL}\t" "$ROWS" > "$ROWS.tmp" 2>/dev/null && mv "$ROWS.tmp" "$ROWS"
printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$ROW_LABEL" "$MODE" "$LOAD" "$W_SURV" "$W_MEM" "$W_P99" "$W_EXP" "$W_PERS" "$WORST_LOST" >> "$ROWS"

REPORT="$ARCHIVE/PHASE-B-REPORT.md"
{
  echo "# Phase B — endurance soak: $ROW_LABEL"
  echo
  echo "Load ${LOAD} req/s, ${DURATION}s, profile \`$PROFILE\`, fault (stop ${GW}-db PG ${FAULT_DUR}s) at ${FAULT_AT}s, $ROUNDS rounds."
  echo "Reconciliation: requests completed (2xx) vs durable rows in \`$TABLE\` after a ${SETTLE}s settle. Headline keeps the worse round."
  echo
  echo "Round stability: **$STAB** (>10% Lost disagreement → up to 3 extra rounds, then recorded as-is)."
  echo
  echo "| round | load | survived | mem bounded | p99 ms | expected | persisted | LOST | slope MB/min |"
  echo "|---|--:|:--:|:--:|--:|--:|--:|--:|--:|"
  awk -F'\t' '{printf "| %s | %s | %s | %s | %s | %s | %s | **%s** | %s |\n",$1,$2,$3,$4,$5,$6,$7,$8,$9}' "$ARCHIVE/rounds.tsv"
  echo; echo "---"; echo
  render_table
} > "$REPORT"
note "=== DONE — report: $REPORT ==="
cat "$REPORT"
