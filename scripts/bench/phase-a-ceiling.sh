#!/usr/bin/env bash
# phase-a-ceiling.sh — Audit-Endurance PHASE A: the governed ceiling of ONE gateway (spec §1).
#
# The question: with its most complete persistence mode ON, what is the highest OPEN-LOOP arrival
# rate the gateway sustains indefinitely? Open-loop (fixed req/s) — NOT the rig's closed-loop
# concurrency — because drain-rate failures are an arrival-rate phenomenon; closed-loop self-throttles
# when the gateway slows and hides exactly what we measure. Uses the loadtest binary's built-in
# open-loop mode (`--stages '@RATE:DURs'`, coordinated-omission-corrected tails).
#
# Per step (default 5 min), a step PASSES only if ALL THREE hold (spec §1):
#   1. memory bounded   — the gateway PROCESS's RSS slope ≈ 0 over the final 3 min (queue drains)
#   2. latency sane     — p99 < SLO (default 2s), so "survived by queueing forever" doesn't count
#   3. complete         — records persisted == requests completed (post-step reconciliation)
# The highest passing step is the GOVERNED CEILING. The first failing step's mode is recorded:
# memory-growth / latency-runaway / record-loss — the column where architectures diverge.
# We RIDE TO THE LIMIT: no early abort. An OOM (host mem ≥97% or the box going ssh-dead) is recorded
# honestly (verdict OOM + time-to-OOM), the box is auto-recovered (EC2 stop/start — ported from
# measure-audit-ceiling.sh), and the run continues to the next step.
#
# RUN ON THE CONTROL BOX (reaches every box + the loadtest box via the inventory):
#   GW=agentgateway nohup scripts/bench/phase-a-ceiling.sh > ~/phaseA-agentgateway.log 2>&1 &
#   tail -f ~/phaseA-agentgateway.log ;  cat $ARCHIVE/PHASE-A-REPORT.md   when done
#
# Persistence must already be ON + provisioned (dedicated DB box per spec §2). No loadtest change —
# this is orchestration around the existing binary, same pattern as measure-audit-ceiling.sh (which
# this generalizes: all gateways, open-loop, per-process RSS + the three pass criteria).
set -uo pipefail
# Detach stdin (→ /dev/null) for the whole run. Launched over ssh with nohup/&, the script's stdin is
# a pipe sshd holds open; the many `ssh` calls (which forward stdin) would then block reading it and
# hang the run. /dev/null gives every ssh child an immediate-EOF stdin. (No task here reads stdin.)
exec </dev/null
BENCH_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$BENCH_DIR/lib.sh"
# lib.sh does `set -euo pipefail`, re-enabling errexit that this script deliberately did NOT want
# (its fatal paths use explicit `|| die`; many `on`/psql calls are expected to return non-zero — e.g.
# TRUNCATE on a table a gateway hasn't created yet). Restore the intended model: keep -u + pipefail,
# drop -e. (Leaving -e on made agentgateway's first store_clear TRUNCATE exit the whole run.)
set +e                       # on/inv_priv, PORT_/PATH_/MODEL_/AUTH_, AUDIT_TABLE_, PG_*
# Override lib.sh's `on` with a bounded, stdin-detached ssh: lib.sh's on has NO timeout (right for
# run.sh's long foreground loads, wrong for our short control calls — a wedged connection would hang
# the whole run). timeout 45 caps it; -n never reads stdin. store_*/rss/gw_restart all go through this.
on(){ local role="$1"; shift; local h; h="$(inv_pub "$role")"; [ -n "$h" ] || return 1; timeout 45 ssh -n "${SSH_OPTS[@]}" "$SSH_USER@$h" "$@"; }
# Load-generator busy CPU % (100 − idle) on the loadtest box. Sampled alongside RSS so a step can
# record the generator's PEAK load: if the generator itself nears saturation, it — not the gateway —
# may be the limit at that rate (a silent co-limit that inflates latency without erroring), and the
# step's ceiling must be read as a LOWER BOUND. Defined after on_lt (below) is available at runtime.
lt_cpu(){ on_lt "top -bn1 2>/dev/null | awk '/%[Cc]pu/{v=100-\$8; printf \"%d\", (v<0?0:v)}'" 2>/dev/null; }

GW="${GW:-${GATEWAY:-agentgateway}}"
PROFILE="${PROFILE:-nonstream-550}"         # 550/150 realistic-chat tier
# Open-loop arrival-rate ladder (req/s) — the SAME for streaming and non-streaming, so a stream row
# compares rate-for-rate against its non-stream twin. This is only possible because the generator was
# profile-optimized to sustain open-loop STREAMING at ~16k req/s on one c6i.4xlarge (SSE parse +
# per-request alloc were the caps; see nexus-loadtest 87b26f0). At 24k the generator tops out ~18k
# for streaming, so a 24k stream step is generator-co-limited — recorded, and the gen_cpu column
# flags it as a lower bound. LiteLLM starts far lower (its GIL ceiling is ~1.1k). Override with RATES=.
case "$GW" in
  litellm) RATES="${RATES:-250 500 1000 2000}";;
  *)       RATES="${RATES:-2000 4000 8000 16000 24000}";;
esac
STEP_DUR="${STEP_DUR:-300}"                 # 5 min per step (spec §1)
SLOPE_WINDOW="${SLOPE_WINDOW:-180}"         # final 3 min for the RSS-slope test
ROUNDS="${ROUNDS:-2}"                       # n=2 (spec §1)
SAMPLE_EVERY="${SAMPLE_EVERY:-5}"           # RSS/host sampling interval (s) — spec §2: 5s
SLO_P99_MS="${SLO_P99_MS:-2000}"            # latency SLO (spec §1)
SLOPE_TOL_MB_MIN="${SLOPE_TOL_MB_MIN:-50}"  # |RSS slope| at/above this MB/min = NOT bounded ("≈0")
COMPLETE_TOL="${COMPLETE_TOL:-0.999}"       # persisted/completed at/above this = complete
OOM_PCT="${OOM_PCT:-97}"                    # host mem% at/above = OOM-imminent (measure-audit semantics);
                                            # we RIDE TO THE LIMIT — no early abort; OOM is recorded honestly
SETTLE="${SETTLE:-${AUDIT_SETTLE_SECONDS:-120}}"  # let the async writer drain before reconciling
ARCHIVE="${ARCHIVE:-$HOME/results-archive-${GW}-phaseA-$(date +%m%d)}"

PORT="$(cfg PORT "$GW")"; PATHQ="$(cfg PATH "$GW")"; MODEL="$(cfg MODEL "$GW")"
AUTH="$(cfg AUTH "$GW")"; [ -n "$AUTH" ] || AUTH="$AUTH_default"
# Resolve the virtual key. nexus mints a real VK on the box (AUTH_nexus=auto) → read it; others use
# the static bearer from lib.sh. VK is resolved after lib/inventory is loaded (needs `on`), below.
STORE="$(store_kind "$GW")"    # pg | clickhouse | file | none — dispatches count/clear/reconcile (lib.sh)

# Which PROCESSES' RSS to sum for the "memory bounded" test — the gateway + its writer/sidecars
# (spec §2). pgrep -f patterns, on the GATEWAY box.
case "$GW" in
  nexus)        RSS_PAT="nexus-ai-gateway|nexus-hub|nats-server";;   # audit pipeline: gateway core + hub writer + NATS queue (nats-server ~49MB). control-plane is config-plane, off the audit hot path — excluded.
  agentgateway) RSS_PAT="agentgateway";;                 # writer is an in-process thread (shared RSS)
  bifrost)      RSS_PAT="bifrost";;
  litellm)      RSS_PAT="litellm";;                       # sum all uvicorn workers
  *)            RSS_PAT="$GW";;
esac

mkdir -p "$ARCHIVE"
STATUS="$ARCHIVE/PHASE-A-STATUS.txt"; RESULTS="$ARCHIVE/steps.tsv"
# Death trap — record the EXACT line + command + rc on any unexpected exit or signal, so a silent
# non-zero exit (e.g. set -u tripping on an unbound var, or a signal) is never a mystery again.
mkdir -p "$ARCHIVE"
trap 'rc=$?; { echo "[$(date +%H:%M:%S)] TRAP exit rc=$rc line=$LINENO cmd=[$BASH_COMMAND]"; } >> "$ARCHIVE/DEATH.txt" 2>/dev/null' EXIT
trap 'rc=$?; { echo "[$(date +%H:%M:%S)] SIGNAL rc=$rc line=$LINENO cmd=[$BASH_COMMAND]"; } >> "$ARCHIVE/DEATH.txt" 2>/dev/null' INT TERM HUP
log(){ echo "[$(date +%H:%M:%S)] $*"; }
note(){ echo "[$(date +'%Y-%m-%dT%H:%M:%S')] $*" >> "$STATUS"; log "$*"; }
printf 'round\trate\tverdict\tfail_mode\tachieved_rps\tok_pct\tp99_ms\trss_base_mb\trss_end_mb\tslope_mb_min\tcompleted\tpersisted\tcomplete_ratio\thost_mem_peak_pct\tgen_cpu_peak_pct\n' > "$RESULTS"
GEN_SAT_PCT="${GEN_SAT_PCT:-90}"   # generator busy-CPU% at/above which a step is flagged: the LOAD
                                   # GENERATOR may be a co-limit, so that step's result is a lower bound

DBPRIV="$(inv_priv "${GW}-db")"; : "${DBPRIV:=$(inv_priv "$GW")}"   # dedicated DB box (§2); fallback co-located
GWPRIV="$(inv_priv "$GW")"
[ -n "$GWPRIV" ] || die "gateway '$GW' not in inventory — provisioned?"

# Sum RSS (MB) of the gateway's process set, on the gateway box.
rss_mb(){ on "$GW" "pids=\$(pgrep -f '$RSS_PAT'); tot=0; for p in \$pids; do r=\$(awk '/^VmRSS:/{print \$2}' /proc/\$p/status 2>/dev/null); tot=\$((tot+\${r:-0})); done; echo \$((tot/1024))" 2>/dev/null; }
# Host unavailable-memory % (the 80% watchdog) — (MemTotal-MemAvailable)/MemTotal.
host_mem_pct(){ on "$GW" "awk '/MemTotal/{t=\$2}/MemAvailable/{a=\$2}END{printf \"%d\",(t-a)/t*100}' /proc/meminfo" 2>/dev/null; }
# Count durable records on the dedicated DB box (persisted). psql runs ON the db box (localhost rule).
gw_restart(){ # restart the gateway's unit(s) in order (nexus: hub→cp→gw); wait for nexus to serve again
  for s in $(gw_services "$GW"); do on "$GW" "sudo systemctl restart $s" >/dev/null 2>&1; done
  if [ "$GW" = nexus ]; then on nexus 'for i in $(seq 1 60); do curl -fsS -o /dev/null http://127.0.0.1:3050/healthz 2>/dev/null && break; sleep 1; done' >/dev/null 2>&1; else sleep 4; fi
}

push_profile(){
  local f="$BENCH_DIR/profiles/${PROFILE}.json"
  [ -f "$f" ] || die "profile not found: $f"
  scp "${SSH_OPTS[@]}" "$f" "$SSH_USER@$(inv_pub loadtest):/tmp/bench-profile-${PROFILE}.json" >/dev/null 2>&1 \
    || die "could not push profile to loadtest box"
}
on_lt(){ timeout 30 ssh -n "${SSH_OPTS[@]}" "$SSH_USER@$(inv_pub loadtest)" "$@" 2>/dev/null; }
gw_reachable(){ on "$GW" true >/dev/null 2>&1; }

# OOM auto-recovery — PORTED FROM measure-audit-ceiling.sh: the box hangs (ssh dead) but the EC2
# instance is alive; stop/start clears RAM. Control box role has ec2:Start/StopInstances; private IP
# is stable across stop/start. The dedicated DB box is untouched — rows that landed before the crash
# remain countable (better forensics than the old co-located topology).
[ -f "$ROOT/deploy.env" ] && . "$ROOT/deploy.env"; AWSR=(--region "${REGION:-us-east-1}")
recover_box(){
  local id; id="$(aws "${AWSR[@]}" ec2 describe-instances --filters "Name=tag:Role,Values=$GW" "Name=instance-state-name,Values=running,stopping,stopped" --query 'Reservations[].Instances[].InstanceId' --output text 2>/dev/null | awk '{print $1}')"
  [ -n "$id" ] || { note "recover: could not find $GW instance id — cannot auto-recover"; return 1; }
  note "recover: stop/start $id to clear the OOM…"
  aws "${AWSR[@]}" ec2 stop-instances  --instance-ids "$id" --force >/dev/null 2>&1
  aws "${AWSR[@]}" ec2 wait instance-stopped --instance-ids "$id" 2>/dev/null
  aws "${AWSR[@]}" ec2 start-instances --instance-ids "$id" >/dev/null 2>&1
  aws "${AWSR[@]}" ec2 wait instance-running --instance-ids "$id" 2>/dev/null
  for _ in $(seq 1 30); do gw_reachable && break; sleep 6; done
  for s in $(gw_services "$GW"); do on "$GW" "sudo systemctl restart $s" >/dev/null 2>&1; done   # bring services up IN ORDER (a bare `start $GW` was a no-op for nexus → box came back not draining)
  if [ "$GW" = nexus ]; then on nexus 'for i in $(seq 1 90); do curl -fsS -o /dev/null http://127.0.0.1:3050/healthz 2>/dev/null && break; sleep 1; done' >/dev/null 2>&1; else sleep 5; fi
  note "recover: $GW back up"
}

run_step(){ # <round> <rate> → one row in steps.tsv
  local r="$1" rate="$2" dir="$ARCHIVE/v$r/rate-$rate"; mkdir -p "$dir"
  local memcsv="$dir/rss.csv" base end slope peak_host=0 verdict fail="" aborted=0
  note "v$r @${rate} req/s — clean store + restart $GW, then ${STEP_DUR}s open-loop"
  store_clear "$GW"; gw_restart
  # Between-step cooldown — the EXISTING suite's gate (CPU idle + sockets drained), reused as-is
  # so the previous step's heat/backlog never bleeds into this step's RSS baseline / p99.
  GATEWAY="$GW" bash "$BENCH_DIR/cooldown.sh" >>"$STATUS" 2>&1 || true
  base="$(rss_mb)"; : "${base:=0}"; end="$base"
  echo "epoch,rss_mb,host_mem_pct,gen_cpu_pct" > "$memcsv"

  local out="/var/log/perf-bench/phaseA-v$r-$rate/$GW" oomflag="$dir/.oom"; rm -f "$oomflag"
  # Background LOCAL sampler (quick foreground ssh per tick — never backgrounded over ssh). RIDES TO
  # THE LIMIT: no early abort. OOM = mem ≥ OOM_PCT, or the box going unreachable 3 ticks in a row
  # (ssh dead — measure-audit's signal); either writes time-to-OOM to oomflag + stops the generator.
  ( ss=$(date +%s); fails=0
    while :; do
      now=$(date +%s); [ $((now-ss)) -ge "$STEP_DUR" ] && break
      m="$(rss_mb)"
      if [ -z "$m" ]; then
        fails=$((fails+1))
        if [ "$fails" -ge 3 ]; then echo $((now-ss)) > "$oomflag"; on_lt "pkill -f '[l]oadtest --config'" >/dev/null 2>&1; break; fi
        sleep "$SAMPLE_EVERY"; continue
      fi
      fails=0; h="$(host_mem_pct)"; : "${h:=0}"
      c="$(lt_cpu)"; : "${c:=0}"          # generator busy-CPU% this tick (co-limit detector)
      echo "$now,$m,$h,$c" >> "$memcsv"
      if [ "$h" -ge "$OOM_PCT" ]; then echo $((now-ss)) > "$oomflag"; on_lt "pkill -f '[l]oadtest --config'" >/dev/null 2>&1; break; fi
      sleep "$SAMPLE_EVERY"
    done ) 2>/dev/null &
  local sampler=$!; disown "$sampler" 2>/dev/null || true
  # FOREGROUND open-loop load — exactly run.sh's pattern (ssh blocks until the load finishes; NOTHING
  # is backgrounded over ssh). timeout = STEP_DUR + 180s: the stage dispatches for STEP_DUR, then the
  # generator waits for in-flight requests to drain (bounded by the profile's 120s per-request timeout)
  # + 15s warmup. A drowning streaming step (p99 in the tens of seconds) needs this slack, else the ssh
  # is killed mid-drain and the summary is read half-written (ok%/p99 come back empty).
  timeout $((STEP_DUR+180)) ssh -n "${SSH_OPTS[@]}" "$SSH_USER@$(inv_pub loadtest)" \
    "sudo rm -rf $out && sudo mkdir -p $out && sudo chown \$(id -u):\$(id -g) $out && /usr/local/bin/loadtest \
       --config /tmp/bench-profile-${PROFILE}.json --target 'http://$GWPRIV:$PORT$PATHQ' \
       --model '$MODEL' --vk '$VK' --header 'X-Bench-Req-Id: {{uuid}}' \
       --stages '@${rate}:${STEP_DUR}s' --out $out > $out/console.txt 2>&1" >/dev/null 2>&1
  # Tear the sampler down. It self-exits at STEP_DUR, so at a clean step-end it is usually ALREADY
  # gone; kill its ssh child first, then the subshell. Every command here is made non-fatal (|| true)
  # under `set -uo pipefail`: killing an already-dead pid returns non-zero, and `wait` on a disowned
  # pid returns 127 — neither is an error, but either could surface as the step's exit status.
  pkill -P "$sampler" 2>/dev/null || true
  kill "$sampler" 2>/dev/null || true
  wait "$sampler" 2>/dev/null || true
  end="$(awk -F, 'END{print $2}' "$memcsv")"; : "${end:=$base}"
  peak_host="$(awk -F, 'NR>1{if($3+0>m)m=$3+0}END{print m+0}' "$memcsv")"
  local peak_gencpu; peak_gencpu="$(awk -F, 'NR>1{if($4+0>m)m=$4+0}END{print m+0}' "$memcsv")"; : "${peak_gencpu:=0}"
  local t_oom=""
  if [ -f "$oomflag" ] || ! gw_reachable; then
    aborted=1; t_oom="$(cat "$oomflag" 2>/dev/null || echo '?')"
    note "v$r @${rate}: OOM after ${t_oom}s (host mem ≥ ${OOM_PCT}% / box unreachable) — recording honestly + auto-recovering"
    recover_box || note "recover FAILED — later steps may run against a dead box"
  fi

  # metrics: ok%/rps/p99 from the summary (warmup EXCLUDED — right for latency/throughput).
  local succ=0 total=0 rps=0 p99=0 okp=0
  read -r succ total rps p99 <<<"$(on_lt "python3 -c \"import json,glob
d=json.load(open(sorted(glob.glob('$out/summary-*.json'))[-1])); a=d.get('aggregate',{}); s=(d.get('stages') or [{}])[-1]; t=s.get('total',{}) or {}
lat=t.get('latency_ms',{}) or {}
print(a.get('successful',0), a.get('total_turns',0) or 0, int(t.get('throughput_rps',0) or 0), int(lat.get('P99',0) or 0))\" 2>/dev/null")"
  : "${succ:=0}"; : "${total:=0}"; : "${rps:=0}"; : "${p99:=0}"
  okp="$(awk "BEGIN{printf \"%.1f\", ($total>0?100*$succ/$total:0)}")"
  # completed for RECONCILIATION = ALL requests the generator ran (jsonl line count, warmup INCLUDED)
  # — the gateway serves + logs warmup requests too, so counting summary-aggregate (warmup-excluded)
  # made persisted/completed read 2.7 on the smoke. Same source measure-audit-ceiling used ('sent').
  local completed; completed="$(on_lt "cat $out/results-*.jsonl 2>/dev/null | wc -l" | tr -dc '0-9')"; : "${completed:=0}"

  # Archive ALL of the generator's per-step artefacts into this step's dir before the next step's
  # `rm -rf $out` wipes them — everything EXCEPT the (potentially huge) results-*.jsonl: the summary
  # JSON (full latency distribution P50/P90/P95/P99/P999, ttft, throughput, generator_health), the
  # human/CSV per-stage reports, the Prometheus metrics snapshot, and the console. steps.tsv keeps only
  # the extracted p99/rps; this preserves the rich raw experiment data for later re-analysis. tar-pipe
  # (not per-file scp) so any new artefact type is captured automatically.
  timeout 60 ssh -n "${SSH_OPTS[@]}" "$SSH_USER@$(inv_pub loadtest)" \
    "tar -C $out -cf - --exclude='results-*.jsonl' . 2>/dev/null" | tar -C "$dir" -xf - 2>/dev/null || true

  # reconcile: ADAPTIVE DRAIN, then count durable rows vs completed (spec §1 criterion 3). A durable-
  # queue gateway (nexus: gateway→NATS→hub→PG, batched COPY) keeps writing AFTER the load ends, so a
  # fixed settle would under-count at high rates and read as false record-loss. Poll store_count until
  # it stops rising (stable across two reads DRAIN_STEP apart) or a hard cap (MAX_DRAIN) — measuring
  # EVENTUAL persistence, the honest completeness signal. bifrost/agentgateway stabilize almost at once
  # (they drop or write synchronously); nexus's queue drains over seconds→minutes. If it never
  # stabilizes within MAX_DRAIN, the backlog couldn't clear at that rate — itself a ceiling signal.
  local persisted ratio prev=-1 waited=0 drained_s=0 stable=0
  local DRAIN_STEP="${DRAIN_STEP:-15}" MAX_DRAIN="${MAX_DRAIN:-900}" DRAIN_STABLE="${DRAIN_STABLE:-3}"
  # Require N CONSECUTIVE stable reads (not one): a durable queue drains in bursts (esp. streaming,
  # whose bigger payloads make the hub drain slowly/burstily), so a single unchanged poll settled
  # PREMATURELY and left a backlog that leaked into the next step (persisted/completed read >1).
  sleep "$SETTLE"
  while :; do
    persisted="$(store_count "$GW")"; : "${persisted:=0}"
    if [ "$persisted" = "$prev" ]; then stable=$((stable+1)); [ "$stable" -ge "$DRAIN_STABLE" ] && break
    else stable=0; fi
    [ "$waited" -ge "$MAX_DRAIN" ] && { note "  drain: HIT MAX_DRAIN ${MAX_DRAIN}s — pipeline may not have fully drained (backlog)"; break; }
    prev="$persisted"; sleep "$DRAIN_STEP"; waited=$((waited+DRAIN_STEP)); drained_s="$waited"
  done
  ratio="$(awk "BEGIN{printf \"%.4f\", ($completed>0?$persisted/$completed:0)}")"
  [ "$drained_s" -gt 0 ] && note "  drain: $GW settled after ${SETTLE}+${drained_s}s (persisted stabilized at $persisted)"

  # RSS slope over the final SLOPE_WINDOW seconds (MB/min) via least-squares on rss.csv.
  slope="$(awk -F, -v w="$SLOPE_WINDOW" 'NR>1{e[NR]=$1;y[NR]=$2;n=NR} END{
    if(n<3){print 0; exit} tmax=e[n];
    c=0; for(i=2;i<=n;i++) if(e[i]>=tmax-w){x[c]=e[i];yy[c]=y[i];c++}
    if(c<3){print 0; exit}
    sx=sy=sxx=sxy=0; for(i=0;i<c;i++){sx+=x[i];sy+=yy[i];sxx+=x[i]*x[i];sxy+=x[i]*yy[i]}
    d=c*sxx-sx*sx; if(d==0){print 0; exit}
    b=(c*sxy-sx*sy)/d; printf "%.2f", b*60      # MB per second → MB per minute
  }' "$memcsv")"; : "${slope:=0}"

  # verdict — all three criteria (spec §1). Watchdog abort = memory-growth (rode toward OOM).
  local mem_ok lat_ok comp_ok
  mem_ok=$(awk -v a="$aborted" -v s="$slope" -v t="$SLOPE_TOL_MB_MIN" 'BEGIN{g=(s>0?s:0); print (a==0 && g<t)?1:0}')   # only POSITIVE growth fails; -v avoids the --N interpolation bug
  # p99 < SLO. The old `p99>0` guard (meant to reject a missing metric) WRONGLY failed a genuinely
  # sub-millisecond gateway: agentgateway (Rust, in-process) returns <0.5ms, which the loadtest reports
  # as integer p99=0 — a real, fast result, not missing data. Gate on completed>0 instead (data
  # exists), and treat p99=0 as passing latency.
  lat_ok=$(awk "BEGIN{print ($aborted==0 && $completed>0 && $p99 < $SLO_P99_MS)?1:0}")
  # 'none' store (portkey) has no records to reconcile → completeness is N/A, don't fail on it.
  if [ "$STORE" = none ]; then comp_ok=1; else comp_ok=$(awk "BEGIN{print ($aborted==0 && $ratio >= $COMPLETE_TOL)?1:0}"); fi
  if [ "$aborted" = 1 ]; then verdict=OOM; fail="OOM@${t_oom}s"
  elif [ "$mem_ok" = 1 ] && [ "$lat_ok" = 1 ] && [ "$comp_ok" = 1 ]; then verdict=PASS; fail="-"
  else
    verdict=FAIL
    if   [ "$mem_ok" != 1 ]; then fail="memory-growth"
    elif [ "$lat_ok" != 1 ]; then fail="latency-runaway"
    else fail="record-loss"; fi
  fi

  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
    "v$r" "$rate" "$verdict" "$fail" "$rps" "$okp" "$p99" "$base" "$end" "$slope" "$completed" "$persisted" "$ratio" "$peak_host" "$peak_gencpu" >> "$RESULTS"
  local gen_flag=""
  [ "$peak_gencpu" -ge "$GEN_SAT_PCT" ] 2>/dev/null && gen_flag="  ⚠ GENERATOR peak ${peak_gencpu}% ≥ ${GEN_SAT_PCT}% — load generator may be a co-limit at this rate; treat as a LOWER BOUND"
  note "v$r @${rate}: $verdict${fail:+ ($fail)}  rps=$rps ok=${okp}% p99=${p99}ms rss ${base}→${end}MB slope=${slope}MB/min persisted=$persisted/$completed (${ratio}) hostmem_peak=${peak_host}% gen_cpu_peak=${peak_gencpu}%${gen_flag}"

}

# ---- main ------------------------------------------------------------------------------------
note "=== PHASE A — governed ceiling · gw:$GW · rates:{$RATES} · ${STEP_DUR}s/step · rounds:$ROUNDS · SLO p99<${SLO_P99_MS}ms ==="
on "$GW" true >/dev/null 2>&1 || die "$GW box not reachable — up + provision it (persistence ON) first"
if store_needs_db "$GW" && [ -z "$DBPRIV" ]; then die "no dedicated DB box '${GW}-db' in inventory — provision the spec §2 topology"; fi
[ "$STORE" = none ] && note "⚠ $GW has NO durable store (OSS stateless) — 'complete' criterion is N/A; ceiling is memory+latency only"
# VK: nexus mints a real one on the box (bench-vk); others use the static bearer.
if [ "$GW" = nexus ] && [ "$AUTH" = auto ]; then
  VK="$(on nexus 'sudo cat /etc/nexus/bench-vk 2>/dev/null')"; [ -n "$VK" ] || die "nexus VK not found (/etc/nexus/bench-vk) — configure nexus first"
else VK="${AUTH#Bearer }"; fi
note "store: $GW → $STORE$( store_needs_db "$GW" && echo " on ${GW}-db" )"
# Pre-flight gate — the EXISTING suite's health.sh (gateway up + actually routing to the mock).
# Health gate WITH RETRY — a just-provisioned/just-restarted gateway can need a few seconds before it
# routes to the mock (bifrost's provision ends with a restart handler; the first probe hit that ~2s
# window and died — but it was healthy moments later). Retry up to ~90s before declaring it down.
_hg=0; for _i in $(seq 1 9); do
  if GATEWAY="$GW" bash "$BENCH_DIR/health.sh" >/dev/null 2>&1; then _hg=1; break; fi
  note "health gate: $GW not ready yet (attempt $_i) — waiting 10s"; sleep 10
done
[ "$_hg" = 1 ] || { GATEWAY="$GW" bash "$BENCH_DIR/health.sh"; die "health gate failed after retries — $GW is not routing to the mock"; }

# CONFIG GATE — after every `gateway.sh up`, prove the intended config actually took effect before
# measuring. Fail-fast (die): a number measured on the wrong config is worse than no number.
if [ "$STORE" = pg ]; then
  sb="$(on "${GW}-db" "sudo -u postgres psql -tAc 'SHOW shared_buffers'" 2>/dev/null | tr -d '[:space:]')"
  la="$(on "${GW}-db" "sudo -u postgres psql -tAc 'SHOW listen_addresses'" 2>/dev/null | tr -d '[:space:]')"
  note "config gate: ${GW}-db shared_buffers=$sb listen_addresses=$la"
  [ "$sb" = "8GB" ] || die "config gate FAILED: ${GW}-db shared_buffers='$sb' (want 8GB) — db box not (re)provisioned with the dedicated tuning"
  case "$la" in '*'*) : ;; *) die "config gate FAILED: ${GW}-db listen_addresses='$la' (want *)";; esac
  # the gateway must actually point at ITS dedicated db box (private IP in its config/env)
  case "$GW" in
    nexus)        on nexus        "sudo grep -q \"@$DBPRIV:5432\" /etc/nexus/nexus.env"            || die "config gate FAILED: nexus DATABASE_URL not pointing at nexus-db ($DBPRIV)";;
    bifrost)      on bifrost      "grep -q \"$DBPRIV\" /opt/bifrost/data/config.json"              || die "config gate FAILED: bifrost config.json not pointing at bifrost-db ($DBPRIV)";;
    agentgateway) on agentgateway "sudo grep -rq \"$DBPRIV\" /etc/agentgateway/ 2>/dev/null"       || die "config gate FAILED: agentgateway config not pointing at agentgateway-db ($DBPRIV)";;
    litellm)      on litellm      "sudo grep -q \"$DBPRIV\" /etc/litellm/config.yaml"              || die "config gate FAILED: litellm config not pointing at litellm-db ($DBPRIV)";;
  esac
  note "config gate: $GW → $DBPRIV wiring verified ✓"
fi
push_profile

for r in $(seq 1 "$ROUNDS"); do for rate in $RATES; do run_step "$r" "$rate"; done; done

# ---- report ----------------------------------------------------------------------------------
REPORT="$ARCHIVE/PHASE-A-REPORT.md"
{
  echo "# Phase A — governed ceiling: $GW"
  echo
  echo "Open-loop arrival-rate steps, ${STEP_DUR}s each, profile \`$PROFILE\`, $ROUNDS rounds. Persistence ON."
  echo "A step PASSES only if all three hold: RSS slope ≈ 0 over the final ${SLOPE_WINDOW}s (|slope| < ${SLOPE_TOL_MB_MIN} MB/min),"
  echo "p99 < ${SLO_P99_MS}ms, and persisted/completed ≥ ${COMPLETE_TOL}. No early abort: an OOM (mem ≥ ${OOM_PCT}% /"
  echo "box unreachable) is recorded as verdict OOM with its time-to-OOM, the box auto-recovered (EC2 stop/start), and the run continues."
  echo
  echo "| round | rate req/s | verdict | fail mode | achieved rps | ok% | p99 ms | RSS base→end MB | slope MB/min | persisted/completed | host mem peak | gen cpu peak |"
  echo "|---|--:|---|---|--:|--:|--:|--:|--:|--:|--:|--:|"
  awk -F'\t' 'NR>1{g=($15==""?"n/a":$15"%"); printf "| %s | %s | %s | %s | %s | %s | %s | %s→%s | %s | %s/%s (%s) | %s%% | %s |\n",$1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$12,$11,$13,$14,g}' "$RESULTS"
  # Honesty note: flag any step where the load generator itself neared saturation (co-limit).
  awk -F'\t' -v s="$GEN_SAT_PCT" 'NR>1 && $15!="" && $15+0>=s{print "> ⚠ gen-cpu co-limit: v"$1" @"$2" req/s ran the generator at "$15"% — that step is a LOWER BOUND (generator, not only the gateway, was near its limit)."}' "$RESULTS"
  echo
  ceil="$(awk -F'\t' 'NR>1 && $3=="PASS"{if($2+0>m)m=$2+0}END{print m+0}' "$RESULTS")"
  if [ "${ceil:-0}" -gt 0 ]; then
    echo "**Governed ceiling: ${ceil} req/s** — the highest open-loop rate that stayed bounded, sane, and complete."
  else
    echo "**No step passed** — even the lowest rate failed a criterion (see the fail-mode column)."
  fi
  echo
  echo "**First failing step (per round):**"
  awk -F'\t' 'NR>1 && ($3=="FAIL"||$3=="OOM") && !seen[$1]++ {printf "- %s: @%s req/s → %s\n",$1,$2,$4}' "$RESULTS"
  echo
  echo "**Crash points (OOM — recorded honestly, box auto-recovered):**"
  awk -F'\t' 'NR>1 && $3=="OOM"{printf "- %s @%s req/s → %s (persisted %s of %s before dying)\n",$1,$2,$4,$12,$11}' "$RESULTS"
} > "$REPORT"
note "=== DONE — report: $REPORT ==="
cat "$REPORT"
