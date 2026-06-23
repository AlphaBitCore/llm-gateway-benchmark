#!/usr/bin/env bash
# monitor.sh — sample server-side resource use on each selected gateway box for
# the duration of a run (the loadtest tool already records client-side RPS +
# latency; this captures the CPU/load picture the gateway actually paid). Writes
# a per-gateway CSV locally and, for nexus, a best-effort CPU pprof.
#
# Start it just before run.sh (e.g. in another terminal, or background it):
#   MON_SECONDS=200 scripts/bench/monitor.sh &
#   scripts/bench/run.sh
set -euo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
load_env

RUN="${RUN_ID:-$(cat "$ROOT/${LOCAL_OUT:-results}/.last-run" 2>/dev/null || date +%Y%m%dT%H%M%SZ)}"
SECONDS_TOTAL="${MON_SECONDS:-200}"
INTERVAL="${MON_INTERVAL:-5}"
mondir="$ROOT/${LOCAL_OUT:-results}/$RUN/monitor"
mkdir -p "$mondir"

# remote one-shot: cpu%busy over 1s + 1-min loadavg + nproc, as "busy load nproc"
remote_sample='a=($(awk "/^cpu /{print \$2,\$3,\$4,\$5,\$6,\$7,\$8}" /proc/stat)); \
t1=$((a[0]+a[1]+a[2]+a[3]+a[4]+a[5]+a[6])); idle1=${a[3]}; sleep 1; \
b=($(awk "/^cpu /{print \$2,\$3,\$4,\$5,\$6,\$7,\$8}" /proc/stat)); \
t2=$((b[0]+b[1]+b[2]+b[3]+b[4]+b[5]+b[6])); idle2=${b[3]}; \
dt=$((t2-t1)); di=$((idle2-idle1)); busy=$(( dt>0 ? (100*(dt-di))/dt : 0 )); \
load=$(awk "{print \$1}" /proc/loadavg); echo "$busy $load $(nproc)"'

inf "monitor run-id $RUN  ${SECONDS_TOTAL}s @ ${INTERVAL}s  → $mondir"
for gw in $GATEWAYS; do echo "epoch,cpu_busy_pct,loadavg1,nproc" > "$mondir/$gw.csv"; done

# nexus CPU profile (file-based pprof, armed via NEXUS_PPROF_* in nexus.env): trigger
# a kill -USR1 capture ~12s in (past warmup, into steady load); pulled after sampling.
if echo "$GATEWAYS" | grep -qw nexus; then
  ( sleep 12; on nexus 'sudo kill -USR1 $(pgrep -f /usr/local/bin/nexus-ai-gateway | head -1) 2>/dev/null' >/dev/null 2>&1 ) &
fi

end=$(( $(date +%s) + SECONDS_TOTAL ))
while [ "$(date +%s)" -lt "$end" ]; do
  for gw in $GATEWAYS; do
    s="$(on "$gw" "$remote_sample" 2>/dev/null || echo '. . .')"
    echo "$(date +%s),$(echo "$s" | awk '{print $1","$2","$3}')" >> "$mondir/$gw.csv"
  done
  sleep "$INTERVAL"
done

# pull the CPU profile the kill -USR1 produced (newest file in the pprof dir).
if echo "$GATEWAYS" | grep -qw nexus; then
  newest="$(on nexus 'ls -t /var/log/nexus-pprof/* 2>/dev/null | head -1')"
  if [ -n "$newest" ]; then
    pull nexus "$newest" "$mondir/nexus-cpu.pprof" && ok "pulled nexus CPU pprof → $mondir/nexus-cpu.pprof"
  else
    warn "no nexus pprof file (is NEXUS_PPROF_ENABLED set + the gateway restarted after?)"
  fi
fi
ok "monitor complete → $mondir"
