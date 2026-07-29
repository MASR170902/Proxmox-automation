#!/bin/bash
# =================================================================
# Proxmox LXC Bulk Destroy - Premium Edition
# Features: Interactive Menu, Safety Confirmations, Colors, Strict Logging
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
    local LEVEL=$1 MSG=$2
    local TS=$(date +"%Y-%m-%d %H:%M:%S")
    case $LEVEL in
        "INFO")    echo -e "${BLUE}[$TS] [INFO]${NC} $MSG" ;;
        "SUCCESS") echo -e "${GREEN}[$TS] [OK]${NC} $MSG" ;;
        "WARN")    echo -e "${YELLOW}[$TS] [WARN]${NC} $MSG" ;;
        "ERROR")   echo -e "${RED}[$TS] [ERROR]${NC} $MSG" ;;
    esac
}

USER_FILE="users.txt"

if [[ ! -f "$USER_FILE" ]]; then
    log "ERROR" "File $USER_FILE tidak ditemukan!"
    exit 1
fi

show_menu() {
    echo -e "${RED}${BOLD}====================================================${NC}"
    echo -e "${RED}${BOLD}          PROXMOX LXC BULK DESTROYER                ${NC}"
    echo -e "${RED}${BOLD}====================================================${NC}"
    echo ""
    echo -e "${RED}  [1]${NC} Destroy ALL (List in $USER_FILE)"
    echo -e "${CYAN}  [0]${NC} Exit"
    echo ""
}

do_destroy() {
    echo -e "${YELLOW}${BOLD}!!! PERINGATAN: Semua LXC dan User di daftar akan dihapus !!!${NC}"
    read -p "Apakah Anda yakin? (y/N): " confirm
    if [[ "$confirm" != "y" ]]; then
        log "INFO" "Operasi dibatalkan."
        return
    fi

    while IFS=', ' read -r LXC_ID USERNAME || [ -n "$LXC_ID" ]; do
        LXC_ID=$(echo "$LXC_ID" | xargs)
        USERNAME=$(echo "$USERNAME" | xargs)
        [[ -z "$LXC_ID" || "$LXC_ID" == \#* ]] && continue

        echo -e "\n${BOLD}--- Processing: $USERNAME (ID: $LXC_ID) ---${NC}"

        # Stop & Destroy
        if pct status "$LXC_ID" &>/dev/null; then
            if [[ "$(pct status "$LXC_ID" | awk '{print $2}')" == "running" ]]; then
                log "INFO" "Menghentikan LXC $LXC_ID..."
                pct stop "$LXC_ID" --force || true
            fi
            log "INFO" "Menghapus LXC $LXC_ID..."
            pct destroy "$LXC_ID" --purge
            log "SUCCESS" "LXC $LXC_ID berhasil dihapus."
        else
            log "WARN" "LXC $LXC_ID tidak ditemukan."
        fi

        # Delete User
        log "INFO" "Menghapus user ${USERNAME}@pve..."
        if pveum user del "${USERNAME}@pve" 2>/dev/null; then
            log "SUCCESS" "User ${USERNAME}@pve dihapus."
        else
            log "WARN" "User ${USERNAME}@pve tidak ditemukan."
        fi
    done < "$USER_FILE"
}

# Main loop
while true; do
    show_menu
    read -p "Pilih menu: " choice
    case "$choice" in
        1) do_destroy ;;
        0) exit 0 ;;
        *) echo "Pilihan tidak valid." ;;
    esac
    read -p "Tekan Enter untuk lanjut..."
done
