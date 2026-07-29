#!/bin/bash
# =================================================================
# Proxmox LXC Automation - Optimized Disable Auto-Boot Script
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

echo -e "${YELLOW}${BOLD}====================================================${NC}"
echo -e "${YELLOW}${BOLD}    PROXMOX AUTOMATION - DISABLE AUTO-BOOT          ${NC}"
echo -e "${YELLOW}${BOLD}====================================================${NC}"

while IFS=', ' read -r LXC_ID USERNAME || [ -n "$LXC_ID" ]; do
    LXC_ID=$(echo "$LXC_ID" | xargs)
    [[ -z "$LXC_ID" || "$LXC_ID" == \#* ]] && continue

    log "INFO" "Menonaktifkan onboot untuk ID: $LXC_ID..."
    if pct set "$LXC_ID" -onboot 0 2>/dev/null; then
        log "SUCCESS" "Container $LXC_ID: Autostart OFF."
    else
        log "ERROR" "Gagal mengatur container $LXC_ID (mungkin ID salah)."
    fi
done < "$USER_FILE"
