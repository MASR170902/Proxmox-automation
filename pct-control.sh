#!/bin/bash
# =================================================================
# Proxmox LXC Bulk Control - Premium Edition with Interactive Menu
# Features: Timeout, Force-stop, Progress Bar, Summary Stats, Colors, Interactive Menu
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
DIM='\033[2m'

# Default configuration
START_NUM=9001
END_NUM=9031
ACTION="${1:-}"
TIMEOUT_SECS=30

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
    echo -e "${CYAN}${BOLD}        PROXMOX LXC CONTROL - INTERACTIVE MENU      ${NC}"
    echo -e "${CYAN}${BOLD}====================================================${NC}"
    echo ""
    echo -e "${BOLD}Range: ${BOLD}${START_NUM}-${END_NUM}${NC}"
    echo ""
    echo -e "${GREEN}  [1]${NC} Start all containers           (start)"
    echo -e "${GREEN}  [2]${NC} Stop all containers            (stop)"
    echo -e "${GREEN}  [3]${NC} Restart all containers         (restart)"
    echo -e "${YELLOW}  [4]${NC} Show status                  (status)"
    echo -e "${BLUE}  [5]${NC} Configure range              (config)"
    echo -e "${RED}  [0]${NC} Exit"
    echo ""
    echo -e "${DIM}Press number or command (start/stop/restart/status/config/exit): ${NC}"
}

# Configure range interactively
configure_range() {
    echo ""
    
    # Helper prompt to avoid shell subshell quoting issues
    prompt_msg() {
        echo -e "${CYAN}$1 (default: $2): ${NC}"
    }
    
    read -p "$(prompt_msg "Start VMID" "$START_NUM")" new_start
    read -p "$(prompt_msg "End VMID" "$END_NUM")" new_end

    [[ -n "$new_start" ]] && START_NUM="$new_start"
    [[ -n "$new_end" ]] && END_NUM="$new_end"

    # Validate
    if [[ "$START_NUM" -gt "$END_NUM" ]]; then
        log "ERROR" "Start VMID cannot be greater than End VMID!"
        return 1
    fi

    log "SUCCESS" "Range updated: $START_NUM - $END_NUM"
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
    out=$(pct status "$vmid" 2>/dev/null) || echo "NOTFOUND"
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
            [ "$status" = "NOTFOUND" ] && { log "WARN" "[$vmid] Not found, skipping."; ((SKIPPED++)); return; }

            log "INFO" "[$vmid] Starting..."
            if timeout "${TIMEOUT_SECS}s" pct start "$vmid" >/dev/null 2>&1; then
                sleep 1
                [ "$(get_status "$vmid")" = "running" ] && { log "SUCCESS" "[$vmid] Started."; ((SUCCESS++)); } \
                    || { log "ERROR" "[$vmid] Start cmd ok but not running."; ((FAILED++)); }
            else
                log "ERROR" "[$vmid] Start timeout/failed (${TIMEOUT_SECS}s)."
                ((FAILED++))
            fi
            ;;

        "stop")
            [ "$status" != "running" ] && { log "WARN" "[$vmid] Not running ($status)."; ((ALREADY++)); return; }

            log "INFO" "[$vmid] Stopping gracefully..."
            if timeout "${TIMEOUT_SECS}s" pct stop "$vmid" >/dev/null 2>&1; then
                sleep 1
                [ "$(get_status "$vmid")" != "running" ] && { log "SUCCESS" "[$vmid] Stopped."; ((SUCCESS++)); } \
                    || { log "WARN" "[$vmid] Still running, forcing..."; force_stop "$vmid"; }
            else
                log "WARN" "[$vmid] Graceful stop timeout, forcing..."
                force_stop "$vmid"
            fi
            ;;

        "status")
            case $status in
                "running")  printf "${BOLD}%-10s${NC} ${GREEN}●${NC} %s\n" "[$vmid]" "RUNNING" ;;
                "stopped")  printf "${BOLD}%-10s${NC} ${RED}●${NC} %s\n" "[$vmid]" "STOPPED" ;;
                "NOTFOUND") printf "${BOLD}%-10s${NC} ${DIM}%s${NC}\n" "[$vmid]" "NOT FOUND" ;;
                *)          printf "${BOLD}%-10s${NC} ${YELLOW}?${NC} %s\n" "[$vmid]" "$status" ;;
            esac
            ;;
    esac
}

# Force stop helper
force_stop() {
    local vmid=$1
    if pct stop "$vmid" --force >/dev/null 2>&1; then
        sleep 1
        [ "$(get_status "$vmid")" != "running" ] && { log "SUCCESS" "[$vmid] Force-stopped."; ((SUCCESS++)); } \
            || { log "ERROR" "[$vmid] Force stop failed."; ((FAILED++)); }
    else
        log "ERROR" "[$vmid] Force stop command failed."
        ((FAILED++))
    fi
}

# Main execution for a specific action
run_action() {
    local mode=$1
    local TOTAL=$((END_NUM - START_NUM + 1))
    local CURRENT=0

    case "$mode" in
        "start"|"stop")
            for vmid in $(seq "$START_NUM" "$END_NUM"); do
                CURRENT=$((CURRENT + 1))
                show_progress "$CURRENT" "$TOTAL"
                process_one "$vmid" "$mode"
            done
            echo  # newline after progress bar
            ;;
        "restart")
            for vmid in $(seq "$START_NUM" "$END_NUM"); do
                CURRENT=$((CURRENT + 1))
                show_progress "$CURRENT" "$TOTAL"
                process_one "$vmid" "stop"
                sleep 2
                process_one "$vmid" "start"
            done
            echo
            ;;
        "status")
            printf "\n${BOLD}%-10s  %s${NC}\n" "VMID" "STATUS"
            for vmid in $(seq "$START_NUM" "$END_NUM"); do
                process_one "$vmid" "status"
            done
            return
            ;;
    esac

    # Summary
    echo -e "\n${BOLD}=== SUMMARY ===${NC}"
    echo -e "  ${GREEN}Success:${NC}  $SUCCESS"
    echo -e "  ${RED}Failed:${NC}   $FAILED"
    echo -e "  ${YELLOW}Skipped:${NC}  $SKIPPED (not found)"
    echo -e "  ${BLUE}Unchanged:${NC} $ALREADY (already in target state)"
    echo -e "  ${BOLD}Total:${NC}    $TOTAL"
}

# Check prerequisites
command -v pct >/dev/null 2>&1 || {
    log "ERROR" "Command 'pct' not found. Run on Proxmox VE node."
    exit 1
}

if [ "$EUID" -ne 0 ]; then
    log "ERROR" "Script must run as root (sudo)."
    exit 1
fi

# Main entry point
main() {
    # If action provided as argument, run it directly
    if [[ -n "$ACTION" ]]; then
        run_action "$ACTION"
        exit 0
    fi

    # Interactive menu loop
    while true; do
        show_menu
        read -r choice
        echo -e "${NC}"  # reset colors

        case "$choice" in
            1|"start")
                run_action "start"
                ;;
            2|"stop")
                run_action "stop"
                ;;
            3|"restart")
                run_action "restart"
                ;;
            4|"status")
                run_action "status"
                ;;
            5|"config")
                configure_range
                ;;
            0|"exit"|"quit")
                echo -e "${GREEN}Goodbye!${NC}"
                exit 0
                ;;
            *)
                echo -e "${RED}Invalid choice: $choice${NC}"
                ;;
        esac
        echo ""
        read -p "Press Enter to continue..." < /dev/null
    done
}

main