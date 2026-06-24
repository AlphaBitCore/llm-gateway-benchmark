#!/usr/bin/env bash
# cooldown.sh — between rounds, make sure each gateway box is truly idle/cool before
# the next run: a fixed settle wait, then poll the box CPU until it falls below the
# idle threshold. Stops the previous round's heat / residual in-flight load / GC from
# bleeding into the next measurement. Run from the control machine (or loadtest box).
#
#   scripts/bench/cooldown.sh
set -euo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
load_env

secs="${COOLDOWN_SECONDS:-45}"
thr="${COOLDOWN_CPU_PCT:-15}"

if [ "$secs" -gt 0 ]; then inf "cooldown: ${secs}s settle"; sleep "$secs"; fi

# 1s-delta CPU busy% from /proc/stat (same sampler as monitor.sh).
remote_busy='a=($(awk "/^cpu /{print \$2,\$3,\$4,\$5,\$6,\$7,\$8}" /proc/stat)); \
t1=$((a[0]+a[1]+a[2]+a[3]+a[4]+a[5]+a[6])); i1=${a[3]}; sleep 1; \
b=($(awk "/^cpu /{print \$2,\$3,\$4,\$5,\$6,\$7,\$8}" /proc/stat)); \
t2=$((b[0]+b[1]+b[2]+b[3]+b[4]+b[5]+b[6])); i2=${b[3]}; \
dt=$((t2-t1)); di=$((i2-i1)); echo $(( dt>0 ? (100*(dt-di))/dt : 0 ))'

# Poll each box until CPU is at/under the idle threshold (cap the wait so a genuinely
# busy box surfaces instead of hanging forever).
for gw in $GATEWAYS; do
  busy=100
  for _ in $(seq 1 40); do
    busy="$(on "$gw" "$remote_busy" 2>/dev/null || echo 100)"
    case "$busy" in ''|*[!0-9]*) busy=100 ;; esac
    [ "$busy" -le "$thr" ] && break
    inf "  $gw still warm (${busy}% > ${thr}%) — waiting"
    sleep 3
  done
  if [ "$busy" -le "$thr" ]; then ok "  $gw idle (${busy}% ≤ ${thr}%)"
  else warn "  $gw did not cool below ${thr}% (last ${busy}%) — proceeding, but the run may be skewed"; fi
done
ok "cooldown complete"
