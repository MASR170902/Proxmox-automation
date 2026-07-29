# Proxmox LXC Automation Suite

**Professional-grade automation scripts for Proxmox VE LXC container & user lifecycle management.**  
Built with **strict error handling**, **interactive wizards**, **persistent configuration**, and **premium colored logging**.

---

## ✨ Features

| Script | Purpose | Highlights |
|--------|---------|------------|
| `create.sh` | **Create** LXC containers + Proxmox users | Interactive Setup Wizard, auto-save `config.cfg`, color logs, `set -euo pipefail` |
| `destroy.sh` | **Destroy** LXC containers + users | Interactive Menu, safety confirmation, reads from `users.txt` |
| `auto_boot.sh` | **Control Auto-Boot** (Enable/Disable/Status) | Interactive Menu, CLI support, visual status icons, reads from `users.txt` |
| `pct-control.sh` | **Bulk Control** (Start/Stop/Restart/Status) | **Integrated with `users.txt`**, Interactive Menu, progress bar, summary stats |

**Common to all scripts:**
- 🔗 **Integrated with `users.txt`**: All scripts use a single source of truth for VMID management.
- 🔒 **Strict Mode**: `set -euo pipefail` — fails fast on any error.
- 🎨 **Premium ANSI Colors**: `[INFO]` 🔵, `[OK]` 🟢, `[WARN]` 🟡, `[ERROR]` 🔴.
- 📝 **Structured Logging**: Timestamped `[YYYY-MM-DD HH:MM:SS] [LEVEL] message`.
- 🧹 **DRY Code**: Shared logging function, clean loops, input sanitization.

---

## 📦 Quick Start

```bash
git clone https://github.com/FatihSatrio/create-lxc-automation.git
cd create-lxc-automation
```

### 1. Prepare `users.txt`
Semua script akan menggunakan file ini sebagai daftar ID yang akan diproses.
```text
101, student01
102, student02
# baris komentar dan baris kosong akan diabaikan
```
Format: `<VMID>, <USERNAME>` (spasi di sekitar koma tidak masalah).

### 2. Run the Wizard (create.sh)
```bash
bash create.sh
```
**First run** → akan menanyakan semua parameter (Template ID, RAM, Disk, Swap, Password, Storage).  
**Subsequent runs** → akan menampilkan nilai tersimpan sebagai default (cukup tekan Enter).

Konfigurasi tersimpan di ➡️ `config.cfg`.

### 3. Other Operations (All Menu-Driven)
```bash
# Kelola status auto-boot (Menu: Enable/Disable/Status)
sudo bash auto_boot.sh

# Kontrol bulk (Menu: Start/Stop/Restart/Status) - Mengikuti daftar di users.txt
sudo bash pct-control.sh

# Penghapusan massal (Menu + Konfirmasi Keamanan)
bash destroy.sh
```

> **Note**: Gunakan `bash` untuk menjalankan script. Tidak perlu `chmod +x`.

---

## ⚙️ Configuration Reference (`config.cfg`)
File ini digenerate otomatis setelah `create.sh` pertama kali dijalankan:
```bash
TEMPLATE_ID="999"
MEMORY="512"
DISK_SIZE="8"
SWAP_SIZE="512"
DEFAULT_PASSWORD="tefa@123"
STORAGE="data01"
```

---

## 🛡️ Safety & Requirements
- **Wajib dijalankan di node Proxmox VE** (membutuhkan `pct`, `pveum`, `pvesm`).
- **Root / sudo** diperlukan untuk operasi container dan pengaturan onboot.
- **Template VM** harus sudah ada (default ID `999`).
- **users.txt** harus valid dan berada di folder yang sama.

---

## 📂 Repository Structure
```
.
├── create.sh                # Interactive creator (wizard + persistence)
├── destroy.sh               # Safe destroyer (menu + users.txt integration)
├── auto_boot.sh             # Auto-boot controller (menu + users.txt integration)
├── pct-control.sh           # Bulk controller (menu + users.txt integration)
├── users.txt                # Single source of truth (VMID, USER)
├── config.cfg               # Auto-generated configuration
└── README.md
```

---

## 📄 License
MIT © [FatihSatrio](https://github.com/FatihSatrio)

---

> **Pro Tip**: Tambahkan `config.cfg` ke `.gitignore` jika Anda ingin menjaga keamanan password dan nama storage lokal agar tidak ter-push ke GitHub.
