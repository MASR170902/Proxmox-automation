#!/bin/bash
# =================================================================
# Proxmox LXC Automation - Optimized Destroy Script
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

USER_FILE="users.txt"

if [[ ! -f "$USER_FILE" ]]; then
    log "ERROR" "File $USER_FILE tidak ditemukan."
    exit 1
fi

echo -e "${RED}${BOLD}====================================================${NC}"
echo -e "${RED}${BOLD}       PROXMOX AUTOMATION - DESTROY MODE            ${NC}"
echo -e "${RED}${BOLD}====================================================${NC}"

while IFS=', ' read -r LXC_ID USERNAME || [ -n "$LXC_ID" ]; do
    LXC_ID=$(echo "$LXC_ID" | xargs)
    USERNAME=$(echo "$USERNAME" | xargs)
    [[ -z "$LXC_ID" || "$LXC_ID" == \#* ]] && continue

    echo -e "\n${BOLD}--- Destroying: $USERNAME (ID: $LXC_ID) ---${NC}"

    # Stop LXC
    if pct status "$LXC_ID" &>/dev/null; then
        LXC_STATUS=$(pct status "$LXC_ID" | awk '{print $2}')
        if [[ "$LXC_STATUS" == "running" ]]; then
            log "INFO" "Menghentikan LXC $LXC_ID..."
            pct stop "$LXC_ID" || log "WARN" "Gagal stop LXC, mungkin sudah berhenti."
        fi

        # Destroy LXC
        log "INFO" "Menghapus LXC $LXC_ID..."
        if pct destroy "$LXC_ID" --purge; then
            log "SUCCESS" "LXC $LXC_ID berhasil dihapus."
        else
            log "ERROR" "Gagal menghapus LXC $LXC_ID."
        fi
    else
        log "WARN" "LXC $LXC_ID tidak ditemukan di node ini."
    fi

    # Delete User
    log "INFO" "Menghapus user Proxmox: ${USERNAME}@pve"
    if pveum user del "${USERNAME}@pve" 2>/dev/null; then
        log "SUCCESS" "User ${USERNAME}@pve berhasil dihapus."
    else
        log "WARN" "User ${USERNAME}@pve tidak ditemukan atau gagal dihapus."
    fi
done < "$USER_FILE"

echo -e "\n${GREEN}Cleanup Selesai.${NC}"
