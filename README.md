# Proxmox LXC Automation Suite

**Professional-grade automation scripts for Proxmox VE LXC container & user lifecycle management.**  
Built with **strict error handling**, **interactive wizards**, **persistent configuration**, and **premium colored logging**.

---

## ✨ Features

| Script | Purpose | Highlights |
|--------|---------|------------|
| `create.sh` | **Create** LXC containers + Proxmox users | Interactive Setup Wizard, auto-save `config.cfg`, color logs, `set -euo pipefail` |
| `destroy.sh` | **Destroy** LXC containers + users | `--purge` flag, graceful stop, safe error handling |
| `disable_auto_boot.sh` | Disable **onboot** for listed containers | Minimal, fast, single-purpose |
| `pct-control.sh` | **Bulk control** (start/stop/restart/status) for VMID range | Modular actions, table output, root check |

**Common to all scripts:**
- 🔒 **Strict Mode**: `set -euo pipefail` — fails fast on any error
- 🎨 **Premium ANSI Colors**: `[INFO]` 🔵, `[OK]` 🟢, `[WARN]` 🟡, `[ERROR]` 🔴
- 📝 **Structured Logging**: Timestamped `[YYYY-MM-DD HH:MM:SS] [LEVEL] message`
- 🧹 **DRY Code**: Shared logging function, clean loops, input sanitization

---

## 📦 Quick Start

```bash
git clone https://github.com/FatihSatrio/create-lxc-automation.git
cd create-lxc-automation
```

### 1. Prepare `users.txt`
```text
101, student01
102, student02
# comments and blank lines are ignored
```
Format: `<VMID>, <USERNAME>` (spaces around comma are fine).

### 2. Run the Wizard (create.sh)
```bash
bash create.sh
```
**First run** → prompts for all parameters (Template ID, RAM, Disk, Swap, Password, Storage).  
**Subsequent runs** → shows saved values as defaults (just press Enter).

Saved config → `config.cfg` (auto-generated, version-control ignored if you add it to `.gitignore`).

### 3. Other Operations
```bash
# Disable auto-boot for all IDs in users.txt
bash disable_auto_boot.sh

# Bulk control range 9001-9031 (edit START_NUM/END_NUM in script if needed)
sudo ./pct-control.sh start
sudo ./pct-control.sh stop
sudo ./pct-control.sh restart
sudo ./pct-control.sh status   # default

# Full teardown (containers + users)
bash destroy.sh
```

---

## ⚙️ Configuration Reference (`config.cfg`)
Generated after first `create.sh` run:
```bash
TEMPLATE_ID="999"
MEMORY="512"
DISK_SIZE="8"
SWAP_SIZE="512"
DEFAULT_PASSWORD="tefa@123"
STORAGE="data01"
```
Edit manually or re-run `create.sh` to overwrite.

---

## 🛡️ Safety & Requirements
- **Run on Proxmox VE node** (needs `pct`, `pveum`, `pvesm`).
- **Root / sudo** required for `pct-control.sh` and container operations.
- **Template VM** must exist (default ID `999`).
- **Storage** must support containers (`pvesm list <storage>` works).

---

## 📂 Repository Structure
```
.
├── create.sh                # Interactive creator (wizard + persistence)
├── destroy.sh               # Safe destroyer with purge
├── disable_auto_boot.sh     # One-liner onboot disabler
├── pct-control.sh           # Range-based bulk controller
├── users.txt                # Your input list (VMID, USER)
├── config.cfg               # Auto-generated (git-ignored recommended)
└── README.md
```

---

## 🧪 Example Workflow
```bash
# 1. Clone & enter
git clone https://github.com/FatihSatrio/create-lxc-automation.git
cd create-lxc-automation

# 2. Edit user list
cat > users.txt <<'EOF'
101, alice
102, bob
103, charlie
EOF

# 3. First run → wizard saves config.cfg
bash create.sh

# 4. Later: just run, defaults loaded
bash create.sh

# 5. Need to wipe a lab?
bash destroy.sh
```

---

## 📄 License
MIT © [Fatih Satrio](https://github.com/FatihSatrio)

---

> **Pro Tip**: Add `config.cfg` to `.gitignore` to keep passwords & local storage names out of git history.