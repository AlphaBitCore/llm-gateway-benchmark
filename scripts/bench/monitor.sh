#!/usr/bin/env bash
# monitor.sh — sample server-side resource use on each selected gateway box for
# the duration of a run (the loadtest tool already records client-side RPS +
# latency; this captures the full resource picture the gateway actually paid:
# CPU, loadavg, memory, disk usage + disk IO, network, and inbound connection
# depth). Writes a per-gateway CSV locally and, for nexus, a best-effort CPU
# pprof. The per-tick sampling runs from remote-sample.sh (pushed to each box).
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

inf "monitor run-id $RUN  ${SECONDS_TOTAL}s @ ${INTERVAL}s  → $mondir"
hdr="epoch,cpu_busy_pct,loadavg1,nproc,mem_used_pct,disk_used_pct,disk_rd_kbps,disk_wr_kbps,net_rx_kbps,net_tx_kbps,established_conns"
# push the sampler to each box once, then sample each tick by running it remotely.
for gw in $GATEWAYS; do
  echo "$hdr" > "$mondir/$gw.csv"
  push "$gw" "$BENCH_DIR/remote-sample.sh" /tmp/bench-sample.sh >/dev/null 2>&1 \
    || warn "could not push sampler to $gw — its CSV will be empty"
done

# nexus CPU profile (file-based pprof, armed via NEXUS_PPROF_* in nexus.env): trigger
# a kill -USR1 capture ~12s in (past warmup, into steady load); pulled after sampling.
# Signal the systemd MainPID directly (NOT pgrep -f, which can match a stale build
# process or the grep itself and miss the real service PID).
if echo "$GATEWAYS" | grep -qw nexus; then
  ( sleep 12; on nexus 'pid=$(systemctl show -p MainPID --value nexus-ai-gateway); [ "${pid:-0}" -gt 0 ] && sudo kill -USR1 "$pid"' >/dev/null 2>&1 ) &
fi

end=$(( $(date +%s) + SECONDS_TOTAL ))
while [ "$(date +%s)" -lt "$end" ]; do
  for gw in $GATEWAYS; do
    port="$(gw_port "$gw")"; port="${port:-0}"
    s="$(on "$gw" "bash /tmp/bench-sample.sh $port" 2>/dev/null || echo '. . . . . . . . . .')"
    echo "$(date +%s) $s" | tr -s ' ' ',' >> "$mondir/$gw.csv"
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
