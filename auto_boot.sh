#!/bin/bash
# =================================================================
# Proxmox LXC Auto-Boot Control - Premium Edition
# Features: Interactive Menu, Enable/Disable Auto-Boot, Colors, Strict Logging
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

USER_FILE="users.txt"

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

# Show interactive menu
show_menu() {
    echo -e "${CYAN}${BOLD}====================================================${NC}"
    echo -e "${CYAN}${BOLD}       PROXMOX LXC AUTO-BOOT CONTROL                ${NC}"
    echo -e "${CYAN}${BOLD}====================================================${NC}"
    echo ""
    echo -e "${GREEN}  [1]${NC} Enable auto-boot for all containers in users.txt"
    echo -e "${RED}  [2]${NC} Disable auto-boot for all containers in users.txt"
    echo -e "${BLUE}  [3]${NC} Show current auto-boot status"
    echo -e "${YELLOW}  [0]${NC} Exit"
    echo ""
    echo -e "${DIM}Press number or command (enable/disable/status/exit): ${NC}"
}

# Process containers with given onboot value
process_auto_boot() {
    local target_value=$1
    local action_text=$2

    if [[ ! -f "$USER_FILE" ]]; then
        log "ERROR" "File $USER_FILE tidak ditemukan."
        return 1
    fi

    log "INFO" "Memproses: $action_text untuk semua container di $USER_FILE"

    local count=0 success=0 failed=0
    while IFS=', ' read -r LXC_ID USERNAME || [ -n "$LXC_ID" ]; do
        LXC_ID=$(echo "$LXC_ID" | xargs)
        [[ -z "$LXC_ID" || "$LXC_ID" == \#* ]] && continue

        ((count++))
        log "INFO" "[$LXC_ID] Setting onboot=$target_value..."
        if pct set "$LXC_ID" -onboot "$target_value" 2>/dev/null; then
            log "SUCCESS" "[$LXC_ID] Auto-boot $action_text."
            ((success++))
        else
            log "ERROR" "[$LXC_ID] Gagal (mungkin ID tidak ada)."
            ((failed++))
        fi
    done < "$USER_FILE"

    echo ""
    log "INFO" "Selesai: ${GREEN}$success sukses${NC}, ${RED}$failed gagal${NC} gagal${NC}, ${BLUE}$count total${NC}."
}

# Show current status
show_status() {
    if [[ ! -f "$USER_FILE" ]]; then
        log "ERROR" "File $USER_FILE tidak ditemukan."
        return 1
    fi

    echo -e "\n${BOLD}%-10s  %s${NC}" "VMID" "AUTO-BOOT"
    while IFS=', ' read -r LXC_ID USERNAME || [ -n "$LXC_ID" ]; do
        LXC_ID=$(echo "$LXC_ID" | xargs)
        [[ -z "$LXC_ID" || "$LXC_ID" == \#* ]] && continue

        local status
        status=$(pct config "$LXC_ID" 2>/dev/null | grep -E '^onboot:' | awk '{print $2}') || status="N/A"
        case "$status" in
            1)  printf "${BOLD}%-10s${NC} ${GREEN}● ENABLED${NC}\n" "[$LXC_ID]" ;;
            0)  printf "${BOLD}%-10s${NC} ${RED}● DISABLED${NC}\n" "[$LXC_ID]" ;;
            *)  printf "${BOLD}%-10s${NC} ${YELLOW}? $status${NC}\n" "[$LXC_ID]" ;;
        esac
    done < "$USER_FILE"
}

# Main entry
main() {
    # Check pct availability
    command -v pct >/dev/null 2>&1 || { log "ERROR" "Command 'pct' not found. Run on Proxmox VE node."; exit 1; }

    if [[ -n "${1:-}" ]]; then
        # CLI mode for automation
        case "$1" in
            enable)  process_auto_boot 1 "ENABLED" ;;
            disable) process_auto_boot 0 "DISABLED" ;;
            status)  show_status ;;
            *) log "ERROR" "Usage: $0 [enable|disable|status]"; exit 1 ;;
        esac
        exit 0
    fi

    # Interactive menu loop
    while true; do
        show_menu
        read -r choice
        echo -e "${NC}"

        case "$choice" in
            1|"enable")
                process_auto_boot 1 "ENABLED"
                ;;
            2|"disable")
                process_auto_boot 0 "DISABLED"
                ;;
            3|"status")
                show_status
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

main "$@"