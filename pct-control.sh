#!/bin/bash
# =================================================================
# Proxmox LXC Automation - Optimized PCT Control Script
# Features: Colors, Strict Logging, Robust Error Handling
# =================================================================

set -euo pipefail
IFS=$'\n\t'

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m'
BOLD='\033[1m'

# Logging
log() {
    local LEVEL=$1
    local MSG=$2
    local TIMESTAMP=$(date +"%Y-%m-%d %H:%M:%S")
    case $LEVEL in
        "INFO")    echo -e "${BLUE}[$TIMESTAMP] [INFO]${NC} $MSG" ;;
        "SUCCESS") echo -e "${GREEN}[$TIMESTAMP] [OK]${NC} $MSG" ;;
        "WARN")    echo -e "${YELLOW}[$TIMESTAMP] [WARN]${NC} $MSG" ;;
        "ERROR")   echo -e "${RED}[$TIMESTAMP] [ERROR]${NC} $MSG" ;;
    esac
}

# Configuration for Range
START_NUM=9001
END_NUM=9031
ACTION="${1:-status}"

echo -e "${CYAN}${BOLD}====================================================${NC}"
echo -e "${CYAN}${BOLD}     PROXMOX LXC CONTROL - RANGE ${START_NUM}-${END_NUM}${NC}"
echo -e "${CYAN}${BOLD}====================================================${NC}"

if [ "$EUID" -ne 0 ]; then
    log "ERROR" "Script harus dijalankan sebagai root (sudo)."
    exit 1
fi

process_lxc() {
    local vmid=$1
    local mode=$2
    
    if ! pct status "$vmid" &>/dev/null; then
        return # Skip if not found
    fi

    case "$mode" in
        "start")
            log "INFO" "[$vmid] Starting..."
            pct start "$vmid" && log "SUCCESS" "[$vmid] Running."
            ;;
        "stop")
            log "INFO" "[$vmid] Stopping..."
            pct stop "$vmid" && log "SUCCESS" "[$vmid] Stopped."
            ;;
        "status")
            local st=$(pct status "$vmid" | awk '{print $2}')
            printf "${BOLD}%-10s${NC} %s\n" "[$vmid]" "$st"
            ;;
    esac
}

case "$ACTION" in
    "start"|"stop"|"status")
        for vmid in $(seq "$START_NUM" "$END_NUM"); do
            process_lxc "$vmid" "$ACTION"
        done
        ;;
    "restart")
        for vmid in $(seq "$START_NUM" "$END_NUM"); do
            process_lxc "$vmid" "stop"
            process_lxc "$vmid" "start"
        done
        ;;
    *)
        log "ERROR" "Usage: $0 [start|stop|restart|status]"
        exit 1
        ;;
esac
