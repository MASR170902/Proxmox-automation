# 🚀 Proxmox LXC Automation Suite

Repositori ini berisi kumpulan script bash profesional untuk manajemen otomatis container LXC dan user di Proxmox VE. Dirancang khusus untuk efisiensi tinggi, konsistensi visual, dan kemudahan konfigurasi melalui satu pusat kendali.

---

## ✨ Fitur Utama

- 🔗 **Integrated with `users.txt`**: Semua script menggunakan `users.txt` sebagai sumber data tunggal (single source of truth).
- ⚙️ **Centralized Configuration**: Pengaturan global (Template ID, Memory, Storage, dll) dikelola melalui `config.cfg`.
- 🖥️ **Interactive UI & Menus**: Dilengkapi dengan menu interaktif, warna ANSI premium, dan progress bar real-time.
- 🛠️ **Robust & Safe**: Menggunakan `set -euo pipefail` dan validasi regex ketat untuk mencegah error input.
- 📊 **Summary Reporting**: Laporan ringkas (Success/Failed/Skipped) setelah setiap operasi selesai.

---

## 📂 Struktur File

| File | Fungsi | Fitur Unggulan |
| :--- | :--- | :--- |
| `create.sh` | **Bulk Create** LXC & Users | Wizard Setup, Manual Input mode, Config Editor |
| `destroy.sh` | **Bulk Remove** LXC & Users | Purge logic, Stop-before-delete, Interactive Menu |
| `pct-control.sh` | **Bulk Control** (Start/Stop/Restart) | Real-time command output, Status monitor, Progress bar |
| `auto_boot.sh` | **Auto-Boot Management** | Enable/Disable bulk mode, Visual status indicators |
| `config.cfg` | **Global Settings** | Pusat konfigurasi resource dan template |
| `users.txt` | **User Database** | Daftar VMID dan Username yang akan diproses |

---

## 🚀 Cara Penggunaan

### 1. Persiapan
Pastikan kamu berada di node Proxmox dan memiliki hak akses root.
```bash
git clone https://github.com/FatihSatrio/create-lxc-automation.git
cd create-lxc-automation
```

### 2. Konfigurasi Database
Isi file `users.txt` dengan format `VMID, Username`:
```text
601, user01
602, user02
605, user05
```

### 3. Menjalankan Script
Semua script mendukung mode interaktif (Menu) atau mode CLI langsung.

**A. Membuat Container & User**
```bash
sudo bash create.sh
```

**B. Kontrol Start/Stop/Restart**
```bash
sudo bash pct-control.sh
```

**C. Manajemen Auto-Boot**
```bash
sudo bash auto_boot.sh
```

**D. Menghapus Container & User**
```bash
sudo bash destroy.sh
```

---

## 🛠️ Konfigurasi (config.cfg)

Kamu bisa mengedit `config.cfg` langsung atau melalui menu **Configuration** di dalam script `create.sh`.

```bash
TEMPLATE_ID="999"      # ID Template LXC asal
MEMORY="512"           # RAM (MB)
DISK_SIZE="3"          # Disk (GB)
STORAGE="hdd"          # Nama storage di Proxmox
DEFAULT_PASSWORD="..." # Password default user pve
```

---

## 📝 Catatan Penting
- Script ini akan otomatis melewati (skip) baris yang tidak valid atau bukan angka di `users.txt`.
- Disarankan untuk menjalankan `status` di `pct-control.sh` terlebih dahulu untuk memastikan daftar container yang terdeteksi.

---

## 🤝 Kontribusi
Punya ide fitur baru? Silakan buka **Issue** atau kirim **Pull Request** ke repositori ini.

**Author:** [Fatih Satrio (Moon)](https://github.com/FatihSatrio)  
**Base Logic:** [MASR170902](https://github.com/MASR170902/Proxmox-automation.git)
