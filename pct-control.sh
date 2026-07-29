#!/bin/bash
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
DIM='\033[2m'

# Configuration
CONFIG_FILE="config.cfg"
USER_FILE="users.txt"
ACTION="${1:-}"
TIMEOUT_SECS=30

# Load config if exists
if [[ -f "$CONFIG_FILE" ]]; then
    source "$CONFIG_FILE"
fi

# Counters
SUCCESS=0
FAILED=0
SKIPPED=0
ALREADY=0

# Logging
log() {
    local LEVEL=$1 MSG=$2
    local TS=$(date +"%Y-%m-%d %H:%M:%S")
    case $LEVEL in
        "INFO")    echo -e "${BLUE}[$TS] [INFO]${NC} $MSG" ;;
        "SUCCESS") echo -e "${GREEN}[$TS] [OK]${NC} $MSG" ;;
        "WARN")    echo -e "${YELLOW}[$TS] [WARN]${NC} $MSG" ;;
        "ERROR")   echo -e "${RED}[$TS] [ERROR]${NC} $MSG" ;;
    esac
}

# Show the main menu
show_menu() {
    echo -e "${CYAN}${BOLD}====================================================${NC}"
    echo -e "${CYAN}${BOLD}        PROXMOX LXC CONTROL - USERS.TXT MODE        ${NC}"
    echo -e "${CYAN}${BOLD}====================================================${NC}"
    echo ""
    echo -e "${BOLD}Target File: ${YELLOW}${USER_FILE}${NC}"
    echo ""
    echo -e "${GREEN}  [1]${NC} Start all listed containers"
    echo -e "${GREEN}  [2]${NC} Stop all listed containers"
    echo -e "${GREEN}  [3]${NC} Restart all listed containers"
    echo -e "${YELLOW}  [4]${NC} Show status of all"
    echo -e "${RED}  [0]${NC} Exit"
    echo ""
    echo -ne "${DIM}Choice: ${NC}"
}

# Progress bar
show_progress() {
    local current=$1 total=$2
    local pct=$((current * 100 / total))
    local bar_len=30
    local filled=$((pct * bar_len / 100))
    local empty=$((bar_len - filled))
    printf "\r${DIM}[${NC}"
    printf "%${filled}s" | tr ' ' '█'
    printf "%${empty}s" | tr ' ' '░'
    printf "${DIM}] %d%% (%d/%d)${NC}" "$pct" "$current" "$total"
}

# Get container status
get_status() {
    local vmid=$1
    local out
    out=$(pct status "$vmid") || echo "NOTFOUND"
    echo "$out" | awk '{print $2}'
}

# Process single container
process_one() {
    local vmid=$1 mode=$2
    local status
    status=$(get_status "$vmid")

    case $mode in
        "start")
            [ "$status" = "running" ] && { log "WARN" "[$vmid] Already running."; ((ALREADY++)); return; }
            [ "$status" = "NOTFOUND" ] && { log "WARN" "[$vmid] Not found."; ((SKIPPED++)); return; }

            echo -e "\n${BOLD}--- [START] CONTAINER $vmid ---${NC}"
            log "INFO" "[$vmid] Starting..."
            if timeout "${TIMEOUT_SECS}s" pct start "$vmid"; then
                sleep 1
                [ "$(get_status "$vmid")" = "running" ] && { log "SUCCESS" "[$vmid] Started."; ((SUCCESS++)); } \
                    || { log "ERROR" "[$vmid] Failed to start."; ((FAILED++)); }
            else
                log "ERROR" "[$vmid] Start failed."
                ((FAILED++))
            fi
            ;;
        "stop")
            [ "$status" != "running" ] && { log "WARN" "[$vmid] Not running."; ((ALREADY++)); return; }

            echo -e "\n${BOLD}--- [STOP] CONTAINER $vmid ---${NC}"
            log "INFO" "[$vmid] Stopping..."
            if timeout "${TIMEOUT_SECS}s" pct stop "$vmid"; then
                sleep 1
                [ "$(get_status "$vmid")" != "running" ] && { log "SUCCESS" "[$vmid] Stopped."; ((SUCCESS++)); } \
                    || { log "WARN" "[$vmid] Forcing..."; force_stop "$vmid"; }
            else
                force_stop "$vmid"
            fi
            ;;
        "status")
            case $status in
                "running")  printf "${BOLD}%-10s${NC} ${GREEN}● RUNNING${NC}\n" "[$vmid]" ;;
                "stopped")  printf "${BOLD}%-10s${NC} ${RED}● STOPPED${NC}\n" "[$vmid]" ;;
                "NOTFOUND") printf "${BOLD}%-10s${NC} ${DIM}NOT FOUND${NC}\n" "[$vmid]" ;;
                *)          printf "${BOLD}%-10s${NC} ${YELLOW}? $status${NC}\n" "[$vmid]" ;;
            esac
            ;;
    esac
}

force_stop() {
    local vmid=$1
    log "INFO" "[$vmid] Force stopping..."
    if timeout "${TIMEOUT_SECS}s" pct stop "$vmid" --force; then
        sleep 1
        [ "$(get_status "$vmid")" != "running" ] && { log "SUCCESS" "[$vmid] Force-stopped."; ((SUCCESS++)); } \
            || { log "ERROR" "[$vmid] Force failed."; ((FAILED++)); }
    else
        log "ERROR" "[$vmid] Force stop command failed."
        ((FAILED++))
    fi
}

# Main execution loop reading from users.txt
run_action() {
    local mode=$1
    if [[ ! -f "$USER_FILE" ]]; then
        log "ERROR" "File $USER_FILE tidak ditemukan."
        return 1
    fi

    # Read IDs into array
    local vmids=()
    while IFS=', ' read -r LXC_ID USERNAME || [ -n "$LXC_ID" ]; do
        # Hanya ambil bagian pertama jika ada spasi, dan pastikan murni angka
        CLEAN_ID=$(echo "$LXC_ID" | cut -d',' -f1 | tr -d '[:space:]')
        
        # Validasi: Hanya proses jika berupa angka (Regex integer positif)
        if [[ "$CLEAN_ID" =~ ^[0-9]+$ ]]; then
            vmids+=("$CLEAN_ID")
        else
            log "WARN" "Mengabaikan entri tidak valid: $LXC_ID"
        fi
    done < "$USER_FILE"

    local TOTAL=${#vmids[@]}
    local CURRENT=0

    if [[ "$TOTAL" -eq 0 ]]; then
        log "WARN" "Tidak ada ID yang ditemukan di $USER_FILE."
        return 0
    fi

    case "$mode" in
        "start"|"stop")
            for vmid in "${vmids[@]}"; do
                CURRENT=$((CURRENT + 1))
                show_progress "$CURRENT" "$TOTAL"
                process_one "$vmid" "$mode"
            done
            echo ""
            ;;
        "restart")
            for vmid in "${vmids[@]}"; do
                CURRENT=$((CURRENT + 1))
                show_progress "$CURRENT" "$TOTAL"
                process_one "$vmid" "stop"
                sleep 2
                process_one "$vmid" "start"
            done
            echo ""
            ;;
        "status")
            printf "\n${BOLD}%-10s  %s${NC}\n" "VMID" "STATUS"
            for vmid in "${vmids[@]}"; do
                process_one "$vmid" "status"
            done
            return
            ;;
    esac

    # Summary
    echo -e "\n${BOLD}=== SUMMARY ===${NC}"
    echo -e "  ${GREEN}Success:${NC}  $SUCCESS"
    echo -e "  ${RED}Failed:${NC}   $FAILED"
    echo -e "  ${YELLOW}Skipped:${NC}  $SKIPPED"
    echo -e "  ${BLUE}Unchanged:${NC} $ALREADY"
    echo -e "  ${BOLD}Total:${NC}    $TOTAL"
}

# Check prerequisites
command -v pct >/dev/null 2>&1 || { log "ERROR" "Run on Proxmox node."; exit 1; }
[ "$EUID" -ne 0 ] && { log "ERROR" "Run as root."; exit 1; }

main() {
    if [[ -n "$ACTION" ]]; then
        run_action "$ACTION"
        exit 0
    fi

    while true; do
        show_menu
        read -r choice
        case "$choice" in
            1|"start") run_action "start" ;;
            2|"stop") run_action "stop" ;;
            3|"restart") run_action "restart" ;;
            4|"status") run_action "status" ;;
            0|"exit") echo -e "${GREEN}Goodbye!${NC}"; exit 0 ;;
            *) echo -e "${RED}Invalid.${NC}" ;;
        esac
        echo ""
        read -p "Press Enter..." < /dev/null
    done
}

main
