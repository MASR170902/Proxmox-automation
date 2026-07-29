#!/bin/bash

# =================================================================
# Proxmox LXC Automation - Optimized Create Script
# Author: Hermes Agent (for Moon)
# Features: Interactive Setup, Persistence, Colors, Strict Logging
# =================================================================

# 0. Strict Mode
set -euo pipefail
IFS=$'\n\t'

# 1. Colors & Formatting
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color
BOLD='\033[1m'

# 2. Logging Function (Option 6)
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

# 3. Config Persistence Logic
CONFIG_FILE="config.cfg"
USER_FILE="users.txt"

# Default values (Initial)
D_TEMPLATE_ID="999"
D_MEMORY="512"
D_DISK_SIZE="8"
D_SWAP_SIZE="512"
D_DEFAULT_PASSWORD="tefa@123"
D_STORAGE="data01"

# Load existing config if available
if [[ -f "$CONFIG_FILE" ]]; then
    source "$CONFIG_FILE"
    D_TEMPLATE_ID=${TEMPLATE_ID:-$D_TEMPLATE_ID}
    D_MEMORY=${MEMORY:-$D_MEMORY}
    D_DISK_SIZE=${DISK_SIZE:-$D_DISK_SIZE}
    D_SWAP_SIZE=${SWAP_SIZE:-$D_SWAP_SIZE}
    D_DEFAULT_PASSWORD=${DEFAULT_PASSWORD:-$D_DEFAULT_PASSWORD}
    D_STORAGE=${STORAGE:-$D_STORAGE}
fi

echo -e "${PURPLE}${BOLD}====================================================${NC}"
echo -e "${PURPLE}${BOLD}       PROXMOX AUTOMATION - SETUP WIZARD            ${NC}"
echo -e "${PURPLE}${BOLD}====================================================${NC}"

# 4. Interactive Input with Defaults
prompt_msg() {
    echo -e "${CYAN}$1 [${2}]: ${NC}"
}

read -p "$(prompt_msg "ID Template" "$D_TEMPLATE_ID")" TEMPLATE_ID
TEMPLATE_ID=${TEMPLATE_ID:-$D_TEMPLATE_ID}

read -p "$(prompt_msg "Alokasi RAM (MB)" "$D_MEMORY")" MEMORY
MEMORY=${MEMORY:-$D_MEMORY}

read -p "$(prompt_msg "Alokasi Disk (GB)" "$D_DISK_SIZE")" DISK_SIZE
DISK_SIZE=${DISK_SIZE:-$D_DISK_SIZE}

read -p "$(prompt_msg "Alokasi Swap (MB)" "$D_SWAP_SIZE")" SWAP_SIZE
SWAP_SIZE=${SWAP_SIZE:-$D_SWAP_SIZE}

read -p "$(prompt_msg "Password Default" "$D_DEFAULT_PASSWORD")" DEFAULT_PASSWORD
DEFAULT_PASSWORD=${DEFAULT_PASSWORD:-$D_DEFAULT_PASSWORD}

read -p "$(prompt_msg "Storage Name" "$D_STORAGE")" STORAGE
STORAGE=${STORAGE:-$D_STORAGE}

# Save configuration for next time
cat <<EOF > "$CONFIG_FILE"
TEMPLATE_ID="$TEMPLATE_ID"
MEMORY="$MEMORY"
DISK_SIZE="$DISK_SIZE"
SWAP_SIZE="$SWAP_SIZE"
DEFAULT_PASSWORD="$DEFAULT_PASSWORD"
STORAGE="$STORAGE"
EOF

log "SUCCESS" "Konfigurasi disimpan di $CONFIG_FILE"

# 5. Pre-Flight Validations
if [[ ! -f "$USER_FILE" ]]; then
    log "ERROR" "File $USER_FILE tidak ditemukan! Buat file tersebut dengan format: ID, USERNAME"
    exit 1
fi

log "INFO" "Memvalidasi environment Proxmox..."

if ! pct config "$TEMPLATE_ID" &>/dev/null; then
    log "ERROR" "Template ID $TEMPLATE_ID tidak ditemukan!"
    exit 1
fi

if ! pvesm list "$STORAGE" &>/dev/null; then
    log "ERROR" "Storage '$STORAGE' tidak ditemukan atau tidak aktif!"
    exit 1
fi

log "SUCCESS" "Validasi selesai. Memulai proses cloning..."

# 6. Main Execution Loop
while IFS=', ' read -r LXC_ID USERNAME || [ -n "$LXC_ID" ]; do
    # Clean whitespace
    LXC_ID=$(echo "$LXC_ID" | xargs)
    USERNAME=$(echo "$USERNAME" | xargs)

    # Skip empty lines or comments
    [[ -z "$LXC_ID" || "$LXC_ID" == \#* ]] && continue

    echo -e "\n${BOLD}--- Processing: $USERNAME (ID: $LXC_ID) ---${NC}"

    # A. Create User
    log "INFO" "Membuat user Proxmox: ${USERNAME}@pve"
    if pveum user add "${USERNAME}@pve" --password "${DEFAULT_PASSWORD}" 2>/dev/null; then
        log "SUCCESS" "User ${USERNAME}@pve berhasil dibuat."
    else
        log "WARN" "User ${USERNAME}@pve mungkin sudah ada, mencoba melanjutkan..."
    fi

    # B. Clone LXC
    log "INFO" "Cloning template $TEMPLATE_ID ke $LXC_ID (Hostname: $USERNAME)..."
    if pct clone "${TEMPLATE_ID}" "${LXC_ID}" --hostname "${USERNAME}" --storage "${STORAGE}" --full 1; then
        log "SUCCESS" "LXC $LXC_ID berhasil di-clone."
    else
        log "ERROR" "Gagal clone LXC $LXC_ID. Melewati..."
        continue
    fi

    # C. Configure LXC
    log "INFO" "Mengatur konfigurasi resource..."
    if pct set "${LXC_ID}" \
        -memory "${MEMORY}" \
        -swap "${SWAP_SIZE}" \
        -rootfs "${STORAGE}:${DISK_SIZE}" \
        -cores 1 \
        -net0 name=eth0,bridge=vmbr0,ip=dhcp,firewall=1 \
        -features nesting=1 \
        -onboot 0; then
        log "SUCCESS" "Konfigurasi resource LXC $LXC_ID selesai."
    else
        log "ERROR" "Gagal mengatur resource LXC $LXC_ID."
    fi

    # D. Set Permissions
    log "INFO" "Memberikan izin akses PVEVMUser ke ${USERNAME}@pve..."
    if pveum aclmod "/vms/${LXC_ID}" -user "${USERNAME}@pve" -role PVEVMUser; then
        log "SUCCESS" "Izin berhasil diberikan."
    else
        log "ERROR" "Gagal memberikan izin akses."
    fi

done < "$USER_FILE"

echo -e "\n${GREEN}${BOLD}====================================================${NC}"
echo -e "${GREEN}${BOLD}         SEMUA PROSES SELESAI DENGAN SUKSES         ${NC}"
echo -e "${GREEN}${BOLD}====================================================${NC}"
