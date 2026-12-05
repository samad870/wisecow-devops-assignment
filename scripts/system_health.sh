#!/usr/bin/env bash
set -euo pipefail
umask 077
CPU_WARNING=${CPU_WARNING:-70}
CPU_CRITICAL=${CPU_CRITICAL:-90}
RAM_WARNING=${RAM_WARNING:-80}
DISK_WARNING=${DISK_WARNING:-80}
INTERVAL=${INTERVAL:-10}
LOG_FILE=${LOG_FILE:-./server_health.log}
log() { printf '[%s] %s\n' "$(date '+%F %T %Z')" "$*" | tee -a "$LOG_FILE"; }
cpu_sample() {
  local u n s i w irq si st
  read -r _ u n s i w irq si st _ < /proc/stat
  echo "$((u+n+s+i+w+irq+si+st)) $((i+w))"
}
[[ -r /proc/stat ]] || { echo "Linux required" >&2; exit 1; }
for threshold in "$CPU_WARNING" "$CPU_CRITICAL" "$RAM_WARNING" "$DISK_WARNING"; do
  [[ "$threshold" =~ ^(0|[1-9][0-9]?|100)$ ]] || { echo "Invalid threshold" >&2; exit 1; }
done
(( CPU_WARNING <= CPU_CRITICAL )) || exit 1
exec 9>"${LOG_FILE}.lock"
flock -n 9 || exit 0
read -r total1 idle1 <<< "$(cpu_sample)"
sleep "$INTERVAL"
read -r total2 idle2 <<< "$(cpu_sample)"
delta=$((total2-total1))
(( delta > 0 )) || { log "ERROR: CPU sample invalid"; exit 1; }
CPU=$((100*(delta-idle2+idle1)/delta))
RAM=$(free -m | awk '/^Mem:/ {if ($2>0) printf "%d",100*($2-$7)/$2; else exit 1}')
DISK=$(df -P / | awk 'NR==2 {gsub(/%/,"",$5); print $5}')
log "CPU=${CPU}% RAM=${RAM}% DISK=${DISK}%"
if (( CPU >= CPU_CRITICAL )); then log "CRITICAL: CPU usage ${CPU}%"
elif (( CPU >= CPU_WARNING )); then log "WARNING: CPU usage ${CPU}%"; fi
if (( RAM >= RAM_WARNING )); then log "WARNING: RAM usage ${RAM}%"; fi
if (( DISK >= DISK_WARNING )); then log "WARNING: root disk usage ${DISK}%"; fi
log "Process count: $(ps -e --no-headers | wc -l)"
log "Top 10 CPU processes:"
ps -eo pid,ppid,comm,%cpu,%mem --sort=-%cpu | sed -n '1,11p' | tee -a "$LOG_FILE"
log "Top 10 RAM processes:"
ps -eo pid,ppid,comm,%cpu,%mem --sort=-%mem | sed -n '1,11p' | tee -a "$LOG_FILE"
