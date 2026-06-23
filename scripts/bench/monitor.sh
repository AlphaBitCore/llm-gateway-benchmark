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

end=$(( $(date +%s) + SECONDS_TOTAL ))
while [ "$(date +%s)" -lt "$end" ]; do
  for gw in $GATEWAYS; do
    s="$(on "$gw" "$remote_sample" 2>/dev/null || echo '. . .')"
    echo "$(date +%s),$(echo "$s" | awk '{print $1","$2","$3}')" >> "$mondir/$gw.csv"
  done
  sleep "$INTERVAL"
done

# nexus: grab a CPU profile snapshot if pprof is exposed (best effort).
if echo "$GATEWAYS" | grep -qw nexus; then
  on nexus 'curl -fsS "http://127.0.0.1:3050/debug/pprof/profile?seconds=15" -o /tmp/nexus-cpu.pprof 2>/dev/null && echo ok || echo none' >/dev/null 2>&1 || true
  pull nexus /tmp/nexus-cpu.pprof "$mondir/nexus-cpu.pprof" 2>/dev/null \
    && ok "pulled nexus CPU pprof → $mondir/nexus-cpu.pprof" \
    || warn "nexus pprof not available (pprof endpoint may be disabled)"
fi
ok "monitor complete → $mondir"
