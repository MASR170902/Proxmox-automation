#!/bin/bash

# Path ke file yang berisi daftar LXC ID dan username
USER_FILE="users.txt"
TEMPLATE_ID="999" # ID template yang sudah ada
MEMORY="512" # Alokasi RAM per LXC
DISK_SIZE="3" # Alokasi disk per LXC (8GB)
SWAP_SIZE="512" # Alokasi swap per LXC (512MB)
DEFAULT_PASSWORD="12345678" # Password default
STORAGE="hdd" # Ganti dengan storage yang mendukung LXC

# Validasi file input
if [[ ! -f "$USER_FILE" ]]; then
    echo "Error: File $USER_FILE tidak ditemukan."
    exit 1
fi

# Validasi template ID
if ! pct config "$TEMPLATE_ID" &>/dev/null; then
    echo "Error: Template dengan ID $TEMPLATE_ID tidak ditemukan."
    exit 1
fi

# Validasi storage
if ! pvesm list "$STORAGE" &>/dev/null; then
    echo "Error: Storage $STORAGE tidak ditemukan atau tidak mendukung LXC container."
    exit 1
fi

# Fungsi untuk membuat satu container
create_lxc() {
    local LXC_ID=$1
    local USERNAME=$2
    
    echo -e "${BOLD}--- [CREATE] LXC $LXC_ID FOR $USERNAME ---${NC}"
    
    # Buat user
    if ! pveum user add "${USERNAME}@pve" --password "${DEFAULT_PASSWORD}"; then
        log "ERROR" "Gagal membuat user ${USERNAME}@pve"
        return 1
    fi

    # Clone
    LXC_HOSTNAME="${USERNAME}"
    if ! pct clone "${TEMPLATE_ID}" "${LXC_ID}" --hostname "${LXC_HOSTNAME}" \
        --storage "${STORAGE}" --full 1; then
        log "ERROR" "Gagal membuat full clone ID ${LXC_ID}"
        return 1
    fi

    # Konfigurasi
    pct set "${LXC_ID}" -memory "${MEMORY}" -swap "${SWAP_SIZE}" -cores 1 \
        -net0 name=eth0,bridge=vmbr0,ip=dhcp,firewall=1 -features nesting=1

    # Izin
    pveum aclmod "/vms/${LXC_ID}" -user "${USERNAME}@pve" -role PVEVMUser
    
    log "SUCCESS" "User ${USERNAME}@pve dan LXC ${LXC_ID} berhasil dibuat."
}

# Fungsi buat semua
create_all() {
    while IFS=', ' read -r LXC_ID USERNAME || [ -n "$LXC_ID" ]; do
        CLEAN_ID=$(echo "$LXC_ID" | cut -d',' -f1 | tr -d '[:space:]')
        [[ -z "$CLEAN_ID" || "$CLEAN_ID" == \#* ]] && continue
        create_lxc "$CLEAN_ID" "$USERNAME"
    done < "$USER_FILE"
}

# Main menu
show_menu() {
    echo -e "${CYAN}${BOLD}====================================================${NC}"
    echo -e "${CYAN}${BOLD}       PROXMOX LXC CREATE AUTOMATION               ${NC}"
    echo -e "${CYAN}${BOLD}====================================================${NC}"
    echo -e "${GREEN}  [1]${NC} Create all containers from users.txt"
    echo -e "${BLUE}  [2]${NC} Create single container (Manual input)"
    echo -e "${YELLOW}  [0]${NC} Exit"
    read -p "Choice: " choice
}

# Integrasi log dan menu
log() { echo -e "[$1] $2"; }
BOLD='\033[1m'; CYAN='\033[0;36m'; GREEN='\033[0;32m'; BLUE='\033[0;34m'; YELLOW='\033[1;33m'; RED='\033[0;31m'; NC='\033[0m'

case "${1:-}" in
    "all") create_all ;;
    *) 
        while true; do
            show_menu
            case "$choice" in
                1) create_all ;;
                2) read -p "VMID: " vmid; read -p "Username: " user; create_lxc "$vmid" "$user" ;;
                0) exit 0 ;;
            esac
        done
        ;;
esac

