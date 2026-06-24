#!/usr/bin/env bash
# remote-sample.sh — one full resource sample of THIS box, printed as a single
# space-separated line (monitor.sh pushes it once per box and calls it each tick):
#
#   cpu_busy% loadavg1 nproc mem_used% disk_used% disk_rd_kbps disk_wr_kbps net_rx_kbps net_tx_kbps established_conns
#
# Arg 1 (optional): the gateway's listen port — counts inbound ESTABLISHED
# connections on it (so a run that backs up shows the queue depth on the box).
# All rate metrics (cpu / disk io / net) use one 1s delta window. No root needed.
set -euo pipefail
port="${1:-0}"

# /proc/stat "cpu" line: $2=user $3=nice $4=system $5=idle $6=iowait $7=irq $8=softirq
# busy = total - idle (iowait counts as busy — matches cooldown.sh's sampler).
read -r ct0 ci0 < <(awk '/^cpu /{print $2+$3+$4+$5+$6+$7+$8, $5}' /proc/stat)
# whole-disk devices only (skip partitions/loop/dm); sectors are 512B.
read -r dr0 dw0 < <(awk '$3 ~ /^(nvme[0-9]+n[0-9]+|xvd[a-z]+|sd[a-z]+)$/{r+=$6; w+=$10} END{print r+0, w+0}' /proc/diskstats)
# /proc/net/dev: per iface "name: rx_bytes ... tx_bytes(9th) ..."; sum all but lo.
read -r nr0 nt0 < <(awk -F: '/:/{n=$1; gsub(/ /,"",n); if(n!="lo"){split($2,b," "); rx+=b[1]; tx+=b[9]}} END{print rx+0, tx+0}' /proc/net/dev)

sleep 1

read -r ct1 ci1 < <(awk '/^cpu /{print $2+$3+$4+$5+$6+$7+$8, $5}' /proc/stat)
read -r dr1 dw1 < <(awk '$3 ~ /^(nvme[0-9]+n[0-9]+|xvd[a-z]+|sd[a-z]+)$/{r+=$6; w+=$10} END{print r+0, w+0}' /proc/diskstats)
read -r nr1 nt1 < <(awk -F: '/:/{n=$1; gsub(/ /,"",n); if(n!="lo"){split($2,b," "); rx+=b[1]; tx+=b[9]}} END{print rx+0, tx+0}' /proc/net/dev)

dt=$((ct1-ct0)); di=$((ci1-ci0))
busy=$(( dt>0 ? (100*(dt-di))/dt : 0 ))
load=$(awk '{print $1}' /proc/loadavg)
ncpu=$(nproc)
# NOTE: the (t>0) MUST be parenthesized — a bare `t>0` in printf args is parsed by
# awk as output redirection (`printf "%d", t` > file), not a comparison.
mem=$(awk '/^MemTotal:/{t=$2} /^MemAvailable:/{a=$2} END{printf "%d", (t>0)?(100*(t-a))/t:0}' /proc/meminfo)
disk=$(df -P / | awk 'NR==2{gsub(/%/,"",$5); print $5+0}')
drk=$(( (dr1-dr0)*512/1024 )); dwk=$(( (dw1-dw0)*512/1024 ))
nrk=$(( (nr1-nr0)/1024 )); ntk=$(( (nt1-nt0)/1024 ))
conns=0
if [ "${port:-0}" -gt 0 ] 2>/dev/null; then
  conns=$(ss -tan 2>/dev/null | awk -v p=":$port" '$1=="ESTAB" && $4 ~ p"$"{c++} END{print c+0}')
fi
echo "$busy $load $ncpu $mem $disk $drk $dwk $nrk $ntk $conns"
