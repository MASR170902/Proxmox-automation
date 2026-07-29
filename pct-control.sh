#!/bin/bash

# Load config
CONFIG_FILE="config.cfg"
if [[ -f "$CONFIG_FILE" ]]; then source "$CONFIG_FILE"; fi
set -o pipefail
# pct-control.sh
# Kontrol Proxmox LXC VMID range (default 9001-9031)
# Usage: sudo ./pct-control.sh [start|stop|restart|status]

# Configuration
USER_FILE="users.txt"
# Read from users.txt
while IFS=', ' read -r vmid username || [ -n "$vmid" ]; do
    [[ -z "$vmid" || "$vmid" == \#* ]] && continue
    # ... logic here ...
done < "$USER_FILE"
TIMEOUT_SECS=30
LOG_DIR="/var/log/lxc-control"
mkdir -p "$LOG_DIR" 2>/dev/null

ACTION="${1:-status}"

if [ "$EUID" -ne 0 ]; then
  echo "Script harus dijalankan sebagai root (sudo)"
  exit 1
fi

if ! command -v pct >/dev/null 2>&1; then
  echo "Command 'pct' tidak ditemukan. Jalankan di node Proxmox."
  exit 1
fi

logfile="$LOG_DIR/pct-${ACTION}-$(date +%Y%m%d_%H%M%S).log"
echo "Action: $ACTION  Range: $START_NUM-$END_NUM  $(date)" >> "$logfile"

check_status() {
  vmid="$1"
  # pct status prints like: status: running  (we take second field)
  status_line=$(pct status "$vmid" 2>/dev/null || true)
  if [ -z "$status_line" ]; then
    echo "NOTFOUND"
    return 0
  fi
  # extract word after colon if present
  if echo "$status_line" | grep -qi "status"; then
    echo "$status_line" | awk -F': ' '{print $2}' | awk '{print $1}'
  else
    # Fallback: try parsing pct list
    st=$(pct list 2>/dev/null | awk -v id="$vmid" '$1==id {print $2}')
    echo "${st:-UNKNOWN}"
  fi
}

start_one() {
  vmid="$1"
  status=$(check_status "$vmid")
  if [ "$status" = "running" ]; then
    echo "[$vmid] already running" | tee -a "$logfile"
    return 0
  fi
  if [ "$status" = "NOTFOUND" ]; then
    echo "[$vmid] not found" | tee -a "$logfile"
    return 1
  fi

  echo -n "[$vmid] starting... " | tee -a "$logfile"
  if timeout "${TIMEOUT_SECS}s" pct start "$vmid" >> "$logfile" 2>&1; then
    sleep 1
    newst=$(check_status "$vmid")
    if [ "$newst" = "running" ]; then
      echo "OK" | tee -a "$logfile"
      return 0
    else
      echo "failed (verify:$newst)" | tee -a "$logfile"
      return 1
    fi
  else
    echo "failed/timeout" | tee -a "$logfile"
    return 1
  fi
}

stop_one() {
  vmid="$1"
  status=$(check_status "$vmid")
  if [ "$status" != "running" ] && [ "$status" != "RUNNING" ]; then
    if [ "$status" = "NOTFOUND" ]; then
      echo "[$vmid] not found" | tee -a "$logfile"
      return 1
    fi
    echo "[$vmid] already stopped" | tee -a "$logfile"
    return 0
  fi

  echo -n "[$vmid] stopping... " | tee -a "$logfile"
  if timeout "${TIMEOUT_SECS}s" pct stop "$vmid" >> "$logfile" 2>&1; then
    sleep 1
    newst=$(check_status "$vmid")
    if [ "$newst" != "running" ]; then
      echo "OK" | tee -a "$logfile"
      return 0
    else
      # coba force (jika tersedia) atau fallback
      echo -n "still running, trying force... " | tee -a "$logfile"
      if pct stop "$vmid" --force >> "$logfile" 2>&1; then
        sleep 1
        final=$(check_status "$vmid")
        if [ "$final" != "running" ]; then
          echo "FORCED OK" | tee -a "$logfile"
          return 0
        fi
      fi
      echo "failed" | tee -a "$logfile"
      return 1
    fi
  else
    echo "failed/timeout" | tee -a "$logfile"
    return 1
  fi
}

case "$ACTION" in
  start)
    success=0; failed=0; already=0; notfound=0
    total=$((END_NUM - START_NUM + 1)); i=0
    for vmid in $(seq "$START_NUM" "$END_NUM"); do
      i=$((i+1))
      printf "\rProgress: [%d/%d] %d%% " "$i" "$total" $((i*100/total))
      check=$(check_status "$vmid")
      if [ "$check" = "running" ]; then
        echo "[$vmid] already running" | tee -a "$logfile"
        already=$((already+1))
        continue
      fi
      if [ "$check" = "NOTFOUND" ]; then
        echo "[$vmid] not found" | tee -a "$logfile"
        notfound=$((notfound+1))
        failed=$((failed+1))
        continue
      fi
      if start_one "$vmid"; then success=$((success+1)); else failed=$((failed+1)); fi
    done
    printf "\nSummary start: success=%d failed=%d already=%d notfound=%d\n" "$success" "$failed" "$already" "$notfound" | tee -a "$logfile"
    ;;

  stop)
    success=0; failed=0; already=0; notfound=0
    total=$((END_NUM - START_NUM + 1)); i=0
    for vmid in $(seq "$START_NUM" "$END_NUM"); do
      i=$((i+1))
      printf "\rProgress: [%d/%d] %d%% " "$i" "$total" $((i*100/total))
      check=$(check_status "$vmid")
      if [ "$check" != "running" ]; then
        if [ "$check" = "NOTFOUND" ]; then
          echo "[$vmid] not found" | tee -a "$logfile"
          notfound=$((notfound+1)); failed=$((failed+1))
        else
          echo "[$vmid] already stopped" | tee -a "$logfile"
          already=$((already+1))
        fi
        continue
      fi
      if stop_one "$vmid"; then success=$((success+1)); else failed=$((failed+1)); fi
    done
    printf "\nSummary stop: success=%d failed=%d already=%d notfound=%d\n" "$success" "$failed" "$already" "$notfound" | tee -a "$logfile"
    ;;

  restart)
    for vmid in $(seq "$START_NUM" "$END_NUM"); do
      printf "\rRestarting %s " "$vmid"
      stop_one "$vmid"
      sleep 1
      start_one "$vmid"
    done
    echo; echo "Restart loop finished" | tee -a "$logfile"
    ;;

  status|*)
    echo "VMID   STATUS" | tee -a "$logfile"
    for vmid in $(seq "$START_NUM" "$END_NUM"); do
      st=$(check_status "$vmid")
      printf "%-6s %s\n" "$vmid" "$st" | tee -a "$logfile"
    done
    ;;
esac
