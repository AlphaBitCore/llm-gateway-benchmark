#!/usr/bin/env bash
# cooldown.sh — between rounds, make sure each gateway box has truly returned to
# baseline before the next run, so the previous round's heat / residual in-flight
# load / GC / audit backlog never bleeds into the next measurement. The gate is
# gateway-specific and auto-adapting: it waits for THAT system's own return to
# baseline rather than a guessed fixed delay. For every gateway we require:
#   1. CPU busy% ≤ COOLDOWN_CPU_PCT (the box is idle), and
#   2. inbound ESTABLISHED connections on its listen port ≈ 0 (last round's
#      sockets fully drained — no in-flight requests still being served).
# For nexus we additionally require the audit pipeline to have drained: the
# traffic_event row count must be STABLE across a 10s window (NATS→PG backlog
# flushed), otherwise the next run's CPU baseline is polluted by audit inserts.
# Run from the control machine (or loadtest box).
#
#   scripts/bench/cooldown.sh
set -euo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
load_env

secs="${COOLDOWN_SECONDS:-45}"
thr="${COOLDOWN_CPU_PCT:-15}"
conn_max="${COOLDOWN_CONN_MAX:-2}"   # allow a couple of idle keep-alive sockets

if [ "$secs" -gt 0 ]; then inf "cooldown: ${secs}s settle"; sleep "$secs"; fi

# 1s-delta CPU busy% from /proc/stat (same sampler as monitor.sh).
remote_busy='a=($(awk "/^cpu /{print \$2,\$3,\$4,\$5,\$6,\$7,\$8}" /proc/stat)); \
t1=$((a[0]+a[1]+a[2]+a[3]+a[4]+a[5]+a[6])); i1=${a[3]}; sleep 1; \
b=($(awk "/^cpu /{print \$2,\$3,\$4,\$5,\$6,\$7,\$8}" /proc/stat)); \
t2=$((b[0]+b[1]+b[2]+b[3]+b[4]+b[5]+b[6])); i2=${b[3]}; \
dt=$((t2-t1)); di=$((i2-i1)); echo $(( dt>0 ? (100*(dt-di))/dt : 0 ))'

# count inbound ESTABLISHED connections on a port (no root needed).
conns_on() {
  local gw="$1" port="$2"
  [ -n "$port" ] || { echo 0; return; }
  on "$gw" "ss -tan 2>/dev/null | awk -v p=':$port' '\$1==\"ESTAB\" && \$4 ~ p\"\$\"{c++} END{print c+0}'" 2>/dev/null || echo 0
}

# nexus only: traffic_event row count (drives the audit-drain-stable gate).
nexus_traffic_count() {
  on nexus "PGPASSWORD='$PG_PASSWORD' psql -h localhost -U '$PG_USER' -d '$PG_DB' -tAc 'SELECT count(*) FROM traffic_event' 2>/dev/null" 2>/dev/null | tr -dc '0-9'
}

int_or() { case "$1" in ''|*[!0-9]*) echo "$2" ;; *) echo "$1" ;; esac; }

for gw in $GATEWAYS; do
  port="$(gw_port "$gw")"
  busy=100; conns=999
  # Gate 1+2: idle CPU AND drained sockets. Cap the wait so a genuinely busy box
  # surfaces instead of hanging forever.
  for _ in $(seq 1 40); do
    busy="$(int_or "$(on "$gw" "$remote_busy" 2>/dev/null || echo 100)" 100)"
    conns="$(int_or "$(conns_on "$gw" "$port")" 999)"
    if [ "$busy" -le "$thr" ] && [ "$conns" -le "$conn_max" ]; then break; fi
    inf "  $gw still warm (cpu ${busy}%>${thr}% | conns ${conns}>${conn_max}) — waiting"
    sleep 3
  done
  if [ "$busy" -le "$thr" ] && [ "$conns" -le "$conn_max" ]; then
    ok "  $gw idle (cpu ${busy}% ≤ ${thr}%, conns ${conns} ≤ ${conn_max})"
  else
    warn "  $gw not fully settled (cpu ${busy}%, conns ${conns}) — proceeding, run may be skewed"
  fi

  # Gate 3 (nexus): audit drain — traffic_event count stable across a 10s window.
  if [ "$gw" = "nexus" ] && [ "${SKIP_NEXUS_DRAIN:-0}" = "1" ]; then
    inf "  SKIP_NEXUS_DRAIN=1 — skipping nexus audit-drain gate (clean guarantees zero-start)"
  elif [ "$gw" = "nexus" ]; then
    prev="$(int_or "$(nexus_traffic_count)" -1)"
    stable=0
    for _ in $(seq 1 12); do
      sleep 10
      cur="$(int_or "$(nexus_traffic_count)" -1)"
      if [ "$cur" -ge 0 ] && [ "$cur" = "$prev" ]; then
        stable=1; ok "  nexus audit drained (traffic_event stable at $cur over 10s)"; break
      fi
      inf "  nexus audit still draining (traffic_event $prev→$cur) — waiting"
      prev="$cur"
    done
    [ "$stable" = 1 ] || warn "  nexus audit did not stabilize (last $prev) — proceeding, baseline may include audit inserts"
  fi
done
ok "cooldown complete"
