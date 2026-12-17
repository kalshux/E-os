# The ISO, then a VM or a USB: implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Any ISO can be tried in a virtual machine or put on a USB stick with one sentence, and `e get e os` downloads, checks and hands over the e os ISO the same way.

**Architecture:** A new `lib/vm.sh` in e ultra holds the VM code (QEMU with OVMF on Linux, VirtualBox on Windows), loaded on demand from the routing rules in `_everyday` next to the burn rules. `try X.iso` asks one question and calls the VM or burn code in the same process. The e os plugin (E-os) downloads the ISO with curl and a GitHub token, checks it, then runs `e try` on it. The e os app gets a button that opens a file dialog and says `try <file>`.

**Tech Stack:** bash (e ultra and the plugin), QEMU, OVMF, VirtualBox's VBoxManage, curl, sha256sum, GTK 4 / libadwaita (the app).

**Spec:** /home/user/e-os/docs/stable-system.md (section 8, the table in section 9, section 16)

## Global Constraints

- e os code and plans stay in the private repo E-os. e ultra (public) only gets general ISO and VM features, nothing that names e os.
- bash with `set -euo pipefail` in e; no new required dependencies. QEMU and OVMF are installed only when a VM is asked for.
- e ultra's new sentences and messages come in all 11 languages (en zh hi es fr ar bn pt ru ur ko). The plugin's stay in English.
- Commits: plain short messages, as kalshux, no attribution lines. `git -c user.name=kalshux -c user.email=kalshux@users.noreply.github.com commit -qm "..."`.
- e ultra's main must pass its tests at every push (the e os package builds from it).
- VM sizes: 4 GB of memory (half the computer's if that's less), half the CPU cores up to 4, a 30 GB disk that only takes the space that's written, UEFI, KVM when it's there.
- VM files live in `~/VMs`. Windows uses VirtualBox installed with winget; it can only be tested with stand-ins.
- The token for downloads is kept in the e ultra settings folder, readable only by its owner.

## Review Focus

1. **ISO paths with spaces or commas** (`~/Downloads/My Distro, v2.iso`): QEMU splits `file=` options on commas, so every path in a `-drive` option has its commas doubled; the VM must start. Pinned in Task 1.
2. **Running the same ISO in a VM a second time:** the disk and UEFI variables are kept, not recreated, so what was installed survives. Pinned in Task 1.
3. **QEMU exits at once** (disk locked because the VM is already running, no display support): e shows QEMU's own error instead of saying it's running. Pinned in Task 1.
4. **No screen** (an SSH session): e says a VM needs a screen instead of starting a VM nobody can see. Pinned in Task 1.
5. **A cut-off or damaged download, or a token GitHub rejects:** the download picks up where it stopped, a file that fails the checksum is deleted, and a saved token that doesn't work is forgotten so the next run asks again. Pinned in Task 6.

---

### Task 1: Run an ISO in a virtual machine on Linux

**Files:**
- Create: `/home/user/e-ultra-/lib/vm.sh`
- Modify: `/home/user/e-ultra-/lib/everyday.sh` (routing next to the burn rules; `_e_iso_path` shared with `_ev_burn`)
- Test: `/home/user/e-ultra-/tests/run.sh` (new section after the burn section)

**Interfaces:**
- Produces (lib/vm.sh):
  - `_e_vm_dir` → `$HOME/VMs`
  - `_e_vm_name ISO` → the file name without `.iso`, every run of characters outside `[A-Za-z0-9._-]` turned into one `-` ("Fedora Workstation 41.iso" → `Fedora-Workstation-41`)
  - `_e_vm_mem` → MB: half of MemTotal in `${E_PROC_MEMINFO:-/proc/meminfo}`, at most 4096; 2048 if it can't be read
  - `_e_vm_cpus` → `nproc` (else `getconf _NPROCESSORS_ONLN`) halved, kept between 1 and 4
  - `_e_vm_kvm` → status 0 when `${E_DEV_KVM:-/dev/kvm}` is readable and writable
  - `_e_vm_firmware [VARS_FILE]` → `CODE|VARS`, the first pair that exists (list below); with VARS_FILE, the first pair whose VARS template has that file's size; status 1 if none
  - `_e_vm_qemu_args NAME [ISO]` → QEMU's arguments, one per line (list below)
  - `_e_vm_need` → status 0 when `${E_VM_QEMU:-qemu-system-x86_64}`, `qemu-img` and firmware are all there
  - `_e_vm_pkgs` → the packages for `$E_PKG_MGR` (list below); status 1 for any other
  - `_e_vm_run ISO` → makes `~/VMs/NAME/` with `disk.qcow2` (`qemu-img create -f qcow2 … 30G`, only if missing) and `efivars.fd` (copied from the VARS template, only if missing), starts QEMU detached (`setsid`, output to `qemu.log`), waits `${E_VM_WAIT:-2}` seconds; if QEMU has exited, prints "The VM didn't start:" and the last 5 lines of the log and returns 1; else prints that it's running and how to start it again
  - `_ev_vm ISO` → sets CMD, X_SHOW, INTENT, `_X` for `run ISO in a vm`
- Produces (lib/everyday.sh): `_e_iso_path ARG` → the file's full path (`_path`, then Downloads for a bare name, as `_ev_burn` does now), or prints "Can't find %s." and exits 1. `_ev_burn` uses it.
- Consumes: `_path`, `_q`, `_xdg`, `_human_path`, `_pkg install`, `_X`, `_t` from e.

Firmware pairs, in order (all but the last under `${E_FW_ROOT:-}`):
```
/usr/share/edk2/x64/OVMF_CODE.4m.fd|/usr/share/edk2/x64/OVMF_VARS.4m.fd
/usr/share/OVMF/OVMF_CODE_4M.fd|/usr/share/OVMF/OVMF_VARS_4M.fd
/usr/share/edk2/ovmf/OVMF_CODE.fd|/usr/share/edk2/ovmf/OVMF_VARS.fd
/usr/share/qemu/ovmf-x86_64-code.bin|/usr/share/qemu/ovmf-x86_64-vars.bin
/usr/share/edk2-ovmf/x64/OVMF_CODE.fd|/usr/share/edk2-ovmf/x64/OVMF_VARS.fd
/usr/share/OVMF/OVMF_CODE.fd|/usr/share/OVMF/OVMF_VARS.fd
/usr/share/qemu/edk2-x86_64-code.fd|/usr/share/qemu/edk2-i386-vars.fd
<QEMU's prefix>/share/qemu/edk2-x86_64-code.fd|<QEMU's prefix>/share/qemu/edk2-i386-vars.fd
```
(QEMU's prefix: the folder above the `bin` that `qemu-system-x86_64` really lives in; this is where Nix and Homebrew keep it.)

QEMU arguments, in order (`,` doubled in every path):
```
-name NAME -machine q35 -accel kvm -cpu host        (no KVM: -accel tcg -cpu max)
-m MB -smp N
-drive if=pflash,format=raw,readonly=on,file=CODE
-drive if=pflash,format=raw,file=~/VMs/NAME/efivars.fd
-drive file=~/VMs/NAME/disk.qcow2,if=none,id=disk,format=qcow2 -device nvme,drive=disk,serial=e-vm
-device qemu-xhci -device usb-tablet -nic user
-drive file=ISO,media=cdrom,readonly=on              (only with an ISO)
```

Packages: pacman `qemu-desktop edk2-ovmf`; apt `qemu-system-x86 qemu-system-gui qemu-utils ovmf`; dnf `qemu-kvm qemu-img qemu-ui-gtk edk2-ovmf`; zypper `qemu-x86 qemu-tools qemu-ui-gtk qemu-ovmf-x86_64`; xbps `qemu edk2-ovmf`; apk `qemu-system-x86_64 qemu-img qemu-ui-gtk ovmf`; nix and nix-env `qemu`.

Sentences (on `$INPUT`, extension in any case, `.iso` only: an `.img` is a disk image for burning):
- `(run|boot|start|open|try|test) [the] [iso|image] X.iso (in|on|inside|with) [a|the|my] (vm|virtual machine|qemu)`
- `(make|create) [a] (vm|virtual machine) (from|with|for) X.iso`

Behavior of `_ev_vm`:
- Linux without `$DISPLAY` and `$WAYLAND_DISPLAY`: "A VM needs a screen to show on, and there isn't one here." exit 1.
- Missing QEMU or firmware: CMD `<_pkg install packages> && _e_vm_run ISO`, X_SHOW `<_pkg install packages> && e run <human path> in a vm`, INTENT `x-install`, IS_DESTRUCTIVE true, `_X 'Installs QEMU to run virtual machines, then runs %s in one.'`. No package list: "e can't install QEMU on this system. Install QEMU and OVMF, then try again." exit 1.
- Else CMD `_e_vm_run ISO`, X_SHOW `qemu-system-x86_64 <args>` (each `_q`'d), INTENT `x-vm`, `_X 'Runs %s in a virtual machine: %s. The VM keeps what you install on it.'` with `_t '%s memory, %s CPU cores, 30 GB disk' "4 GB" 4` (memory as GB with at most one decimal).
- Before CMD, one line when there's no KVM: no `/dev/kvm` → "KVM is off, so the VM will be slow. Turn on virtualization (Intel VT-x or AMD-V) in the computer's firmware settings."; there but not usable → "You can't use KVM yet, so the VM will be slow. To fix it: %s, then log out and back in." with `sudo usermod -aG kvm $USER`.

- [ ] **Step 1: Write the failing tests**

Set up after the burn section: `VMB=$SANDBOX/vmbin` with stand-ins `qemu-system-x86_64` (writes `"$@"` one per line to `$SANDBOX/qemu.args`, then sleeps 3, or prints `$FAKE_QEMU_ERR` and exits 1 when that is set), `qemu-img` (writes its args to `$SANDBOX/qemu-img.args` and creates the file named by its 3rd argument), `nproc` (echoes `${FAKE_NPROC:-8}`); `FW=$SANDBOX/fw` with `usr/share/OVMF/OVMF_CODE_4M.fd` and a 540672-byte `OVMF_VARS_4M.fd`; `$SANDBOX/kvm` (a plain file, mode 600); `$SANDBOX/meminfo` with `MemTotal: 16303456 kB`; `head -c 4096 /dev/zero > "$HOME/Downloads/Fedora Workstation 41.iso"`.

```bash
vmenv() { PATH="$VMB:$PATH" DISPLAY=:0 E_FW_ROOT="$FW" E_DEV_KVM="$SANDBOX/kvm" E_PROC_MEMINFO="$SANDBOX/meminfo" E_VM_WAIT=1 "$@"; }
vm() { vmenv picked "$@"; }
vm_says() { vmenv said "$@"; }
F41="$HOME/Downloads/Fedora Workstation 41.iso"
check '[[ "$(vm run "Fedora Workstation 41.iso" in a vm)" == "qemu-system-x86_64 -name Fedora-Workstation-41 -machine q35 -accel kvm -cpu host -m 4096 -smp 4 "* ]]' "run an ISO in a vm: QEMU with KVM, 4 GB, 4 cores"
check '[[ "$(vm run "Fedora Workstation 41.iso" in a vm)" == *"OVMF_CODE_4M.fd"*"efivars.fd"*"disk.qcow2"*"media=cdrom"* ]]' "the vm boots with UEFI from the ISO"
check '[[ "$(vm_says run "Fedora Workstation 41.iso" in a virtual machine)" == *"4 GB memory, 4 CPU cores, 30 GB disk"* ]]' "says the VM's size"
printf 'MemTotal: 3000000 kB\n' > "$SANDBOX/meminfo"
check '[[ "$(FAKE_NPROC=2 vm run "Fedora Workstation 41.iso" in a vm)" == *"-m 1464 -smp 1 "* ]]' "a small computer: half its memory and cores"
printf 'MemTotal: 16303456 kB\n' > "$SANDBOX/meminfo"
check '[[ "$(E_DEV_KVM=/nonexistent vm run "Fedora Workstation 41.iso" in a vm)" == *"-accel tcg -cpu max"* ]]' "no KVM: QEMU's own CPU"
check '[[ "$(E_DEV_KVM=/nonexistent vm_says run "Fedora Workstation 41.iso" in a vm)" == *"VT-x or AMD-V"* ]]' "no KVM: says how to turn it on"
check '[[ "$(vm make a vm from "Fedora Workstation 41.iso")" == qemu-system-x86_64* ]]' "make a vm from an ISO"
check '[[ "$(PATH="$VMB:$PATH" E_FW_ROOT="$FW" E_DEV_KVM="$SANDBOX/kvm" said run "Fedora Workstation 41.iso" in a vm)" == *"needs a screen"* ]]' "no screen: says so"
check '[[ "$(E_VM_QEMU=no-qemu-here E_PKG_MGR=pacman vm run "Fedora Workstation 41.iso" in a vm)" == "pacman -S --needed --noconfirm qemu-desktop edk2-ovmf && "* ]]' "no QEMU: installs it first (Arch)"
check '[[ "$(E_VM_QEMU=no-qemu-here vm run "Fedora Workstation 41.iso" in a vm)" == "apt-get install -y qemu-system-x86 qemu-system-gui qemu-utils ovmf && "* ]]' "no QEMU: installs it first (Debian)"
check '[[ "$(E_FW_ROOT=$SANDBOX/nofw vm run "Fedora Workstation 41.iso" in a vm)" == *"apt-get install -y "*ovmf* ]]' "no UEFI firmware: installs it"
check '[[ "$(vm_says run missing.iso in a vm)" == *"find"*"missing.iso"* ]]' "says when the ISO isn't there"
# the real thing, with the stand-in QEMU
vmenv run run "Fedora Workstation 41.iso" in a vm >/dev/null
check '[[ -f "$HOME/VMs/Fedora-Workstation-41/disk.qcow2" && -f "$HOME/VMs/Fedora-Workstation-41/efivars.fd" ]]' "the vm gets a disk and its own UEFI settings"
check 'grep -qx "30G" "$SANDBOX/qemu-img.args"' "the disk is 30 GB"
echo installed > "$HOME/VMs/Fedora-Workstation-41/disk.qcow2"; rm -f "$SANDBOX/qemu-img.args"
vmenv run run "Fedora Workstation 41.iso" in a vm >/dev/null
check '[[ "$(cat "$HOME/VMs/Fedora-Workstation-41/disk.qcow2")" == installed && ! -f "$SANDBOX/qemu-img.args" ]]' "running the ISO again keeps the vm's disk"
check '[[ "$(FAKE_QEMU_ERR="Failed to get write lock" vmenv run run "Fedora Workstation 41.iso" in a vm)" == *"didn't start"*"write lock"* ]]' "QEMU's error is shown when it doesn't start"
cp "$F41" "$HOME/Downloads/My Distro, v2.iso"
vmenv run run "My Distro, v2.iso" in a vm >/dev/null
check 'grep -qx "file=$HOME/Downloads/My Distro,, v2.iso,media=cdrom,readonly=on" "$SANDBOX/qemu.args"' "a comma in the path is doubled for QEMU"
```

- [ ] **Step 2: Run them and see them fail**

Run: `cd /home/user/e-ultra- && setsid -w bash tests/run.sh 2>&1 | tail -25`
Expected: FAIL lines for each new check (e answers "No app, file or command called …").

- [ ] **Step 3: Write `lib/vm.sh` and the routing**

In `_everyday`, before the burn rules: when `$INPUT` matches a VM sentence, `declare -f _ev_vm &>/dev/null || source "$_E_LIB_DIR/vm.sh"` and call `_ev_vm "<the X.iso part>"`. Refactor the file lookup out of `_ev_burn` into `_e_iso_path`. `_e_vm_firmware` with a VARS_FILE compares sizes with `stat -c %s` (fallback `wc -c <`).

- [ ] **Step 4: Run the whole suite**

Run: `cd /home/user/e-ultra- && setsid -w bash tests/run.sh 2>&1 | tail -5`
Expected: all pass, `0 failed`.

- [ ] **Step 5: Commit**

```bash
git add lib/vm.sh lib/everyday.sh tests/run.sh
git -c user.name=kalshux -c user.email=kalshux@users.noreply.github.com commit -qm "Run an ISO in a virtual machine"
```

### Task 2: Start and delete a VM by name

**Files:**
- Modify: `/home/user/e-ultra-/lib/vm.sh`, `/home/user/e-ultra-/lib/everyday.sh`
- Test: `/home/user/e-ultra-/tests/run.sh`

**Interfaces:**
- Consumes: Task 1's `_e_vm_dir`, `_e_vm_qemu_args`, `_e_vm_need`, `_e_vm_pkgs`, the launch code in `_e_vm_run` (split out as `_e_vm_launch NAME [ISO]`).
- Produces: `_e_vm_list` → VM names, one per line (folders in `~/VMs` holding `disk.qcow2` or `NAME.vbox`); `_e_vm_pick WORDS` → the VM's name: an exact match (any case), else the only name containing every word; several → a menu (`helper_box`, prompt "Which VM?"), or in a dry run "More than one VM matches: %s. Say which one, like: %s" and exit 1; none → "There's no VM called %s. Your VMs: %s" or, with no VMs, "You have no VMs yet. Make one with: e run linux.iso in a vm", exit 1. No words: the only VM, or the menu. `_e_vm_start NAME`, `_e_vm_delete NAME`, `_ev_vm_start WORDS`, `_ev_vm_delete WORDS`.

Sentences (on `$I`, checked after the run-an-ISO ones):
- `(start|boot|run|open|launch) [up] [the|my] [WORDS] (vm|virtual machine)` → start: CMD `_e_vm_start NAME`, X_SHOW the QEMU line without the ISO, INTENT `x-vm`, `_X 'Starts the %s virtual machine again, without the ISO.'`
- `(delete|remove|erase) [the|my] [WORDS] (vm|virtual machine)` → delete: CMD `_e_vm_delete NAME`, X_SHOW `rm -r ~/VMs/NAME`, INTENT `x-vm-delete`, IS_DESTRUCTIVE true (asks even with confirm_delete off), `_X 'Deletes the %s virtual machine and its disk (%s). Whatever is installed in it is gone for good.'` with the size from `du -sh`.

- [ ] **Step 1: Write the failing tests**

```bash
rm -rf "$HOME/VMs"; mkdir -p "$HOME/VMs/ubuntu-24.04-desktop-amd64" "$HOME/VMs/debian-12"; touch "$HOME/VMs/ubuntu-24.04-desktop-amd64/disk.qcow2" "$HOME/VMs/debian-12/disk.qcow2"
check '[[ "$(vm start the ubuntu vm)" == "qemu-system-x86_64 -name ubuntu-24.04-desktop-amd64 "* && "$(vm start the ubuntu vm)" != *cdrom* ]]' "start a vm by part of its name, without the ISO"
check '[[ "$(vm boot my debian-12 virtual machine)" == *"-name debian-12 "* ]]' "boot a vm by its whole name"
check '[[ "$(vm_says start the arch vm)" == *"no VM called arch"*"debian-12"*"ubuntu-24.04-desktop-amd64"* ]]' "an unknown name lists the VMs"
check '[[ "$(vm_says start the vm)" == *"More than one VM"* ]]' "several VMs and no name: says so in a dry run"
check '[[ "$(printf "2\n" | vmenv bash "$E" start the vm 2>&1)" == *"Which VM?"* && "$(cat "$SANDBOX/qemu.args")" == *"-name"*"ubuntu-24.04-desktop-amd64"* ]]' "several VMs and no name: a menu"
check '[[ "$(vm delete the debian vm)" == "rm -r ~/VMs/debian-12" ]]' "delete a vm"
check '[[ "$(vm_says delete the debian vm)" == *"gone for good"* ]]' "delete says what's lost"
run ultra set confirm_delete no >/dev/null
check '[[ "$(vmenv run delete the debian vm)" == *"Run it?"* && -d "$HOME/VMs/debian-12" ]]' "deleting a vm always asks first"
run ultra set confirm_delete yes >/dev/null
check '[[ "$(echo y | vmenv bash "$E" delete the debian vm 2>&1)" == *"debian-12"* && ! -d "$HOME/VMs/debian-12" ]]' "yes deletes it"
check '[[ "$(vm start the vm)" == *"-name ubuntu-24.04-desktop-amd64 "* ]]' "one vm left: start the vm starts it"
```

- [ ] **Step 2: Run them and see them fail** — `setsid -w bash tests/run.sh 2>&1 | tail -20`; Expected: the new checks FAIL.
- [ ] **Step 3: Write `_e_vm_list`, `_e_vm_pick`, start and delete, and their rules**
- [ ] **Step 4: Run the whole suite** — Expected: `0 failed`.
- [ ] **Step 5: Commit** — `git add lib/vm.sh lib/everyday.sh tests/run.sh`, message "Start and delete virtual machines by name".

### Task 3: `try X.iso`: a virtual machine or a USB stick

**Files:**
- Modify: `/home/user/e-ultra-/lib/vm.sh`, `/home/user/e-ultra-/lib/everyday.sh`, `/home/user/e-ultra-/lib/windows.sh` (the Rufus answer becomes `_win_burn`, used by `_windows_match` and `_ev_try`), `/home/user/e-ultra-/e` (only if `install X.iso` is caught by the app-kinds check first)
- Test: `/home/user/e-ultra-/tests/run.sh`

**Interfaces:**
- Consumes: `_ev_vm` (Task 1), `_ev_burn`, `_e_iso_files`, `_e_iso_path`, `helper_box`.
- Produces: `_ev_try ARG` → ARG empty: the newest `.iso` from `_e_iso_files`; none → "No ISO files in Downloads or this folder. Say which one, like: e try ~/linux.iso" exit 1. Dry run: prints "Run it in a virtual machine, or put it on a USB stick?", then `→ e run <human path> in a vm` / "Run it in a virtual machine" and `→ e burn <human path> to usb` / "Put it on a USB stick to install it on a computer" (the layout of `_app_kind_offer`'s dry run), "Dry run: nothing was changed.", exit 0. Else `helper_box "e: <file name>" "Run it in a virtual machine, or put it on a USB stick?" <the two labels>`: 1 → `_ev_vm ISO`; 2 → `_ev_burn ISO usb` (Windows: `_win_burn`); 0 → "Cancelled. Nothing was changed." exit 0.

Sentences: `(try|test|open|install|boot) [the|this] [iso|image] X.iso` → `_ev_try X.iso`; `try`, `try an iso`, `try a linux iso`, `try a distro` → `_ev_try ""`.

- [ ] **Step 1: Write the failing tests**

```bash
touch -d "2 days ago" "$HOME/Downloads/nixos.iso"
check '[[ "$(vm try "Fedora Workstation 41.iso")" == "e run ~/Downloads/Fedora Workstation 41.iso in a vm" ]]' "try an ISO: a vm first"
check '[[ "$(vm_says try "Fedora Workstation 41.iso")" == *"virtual machine, or put it on a USB stick?"*"e burn ~/Downloads/Fedora Workstation 41.iso to usb"*"install it on a computer"* ]]' "try an ISO: or a USB stick"
check '[[ "$(vm open "Fedora Workstation 41.iso")" == "e run "*"in a vm" ]]' "open an ISO asks the same"
check '[[ "$(vm install "Fedora Workstation 41.iso")" == "e run "*"in a vm" ]]' "install an ISO asks the same"
check '[[ "$(vm try)" == "e run ~/Downloads/My Distro, v2.iso in a vm" ]]' "try on its own: the newest ISO"
check '[[ "$(printf "1\n" | vmenv bash "$E" try nixos.iso 2>&1)" == *"Run it in a virtual machine"* && "$(cat "$SANDBOX/qemu.args")" == *"nixos.iso,media=cdrom"* ]]' "picking the vm runs it"
check '[[ "$(printf "2\nn\n" | E_SYS_BLOCK="$SB" E_PROC_MOUNTS="$SANDBOX/mounts" vmenv bash "$E" try nixos.iso 2>&1)" == *"of=/dev/sdb"*"Run it?"* ]]' "picking the USB stick burns it, after asking"
check '[[ "$(printf "q\n" | vmenv bash "$E" try nixos.iso 2>&1)" == *"Cancelled"* ]]' "the question can be cancelled"
check '[[ "$(cd "$SANDBOX" && HOME=$SANDBOX/empty vm_says try)" == *"No ISO files"* ]]' "try with no ISO anywhere"
check '[[ "$(E_OS=windows vm_says try nixos.iso)" == *"e burn"* ]]' "try on Windows asks too"
```

- [ ] **Step 2: Run them and see them fail** — Expected: the new checks FAIL.
- [ ] **Step 3: Write `_ev_try`, `_win_burn` and the rules**
- [ ] **Step 4: Run the whole suite** — Expected: `0 failed` (the existing Windows burn check still passes through `_win_burn`).
- [ ] **Step 5: Commit** — message "Try an ISO: in a virtual machine or on a USB stick".

### Task 4: VirtualBox on Windows

**Files:**
- Modify: `/home/user/e-ultra-/lib/vm.sh`
- Test: `/home/user/e-ultra-/tests/run.sh`

**Interfaces:**
- Consumes: `_e_vm_dir`, `_e_vm_name`, `_e_vm_mem`, `_e_vm_cpus`, `_e_vm_pick`, `_winpath`, `$_E_WIN`.
- Produces: `_e_vbox` → VBoxManage's path: `command -v VBoxManage`, `VBoxManage.exe`, `${VBOX_MSI_INSTALL_PATH}VBoxManage.exe` (through `cygpath -u`), `/c/Program Files/Oracle/VirtualBox/VBoxManage.exe`; status 1 if none. `_e_vbox_steps NAME [ISO|-]` → VBoxManage argument lists, one step per line, each `printf %q`-quoted; `_e_vm_run`, `_e_vm_start` and `_e_vm_delete` use them when `$_E_WIN`, running each line with `eval "\"\$vbox\" $line"`.

Steps for a new VM (no `~/VMs/NAME/NAME.vbox`):
```
createvm --name NAME --ostype Linux_64 --basefolder WIN(~/VMs) --register
modifyvm NAME --memory MB --cpus N --firmware efi --graphicscontroller vmsvga --vram 128 --nic1 nat --mouse usbtablet --usbohci on
createmedium disk --filename WIN(~/VMs/NAME/NAME.vdi) --size 30720
storagectl NAME --name SATA --add sata --controller IntelAhci --portcount 2
storageattach NAME --storagectl SATA --port 0 --device 0 --type hdd --medium WIN(~/VMs/NAME/NAME.vdi)
storageattach NAME --storagectl SATA --port 1 --device 0 --type dvddrive --medium WIN(ISO)
startvm NAME
```
An existing VM with an ISO: the last two. Start (`-`): `storageattach … --medium emptydrive`, then `startvm NAME`. Delete: `unregistervm NAME --delete`, then `rm -rf ~/VMs/NAME`.
No VBoxManage: CMD `winget install --id Oracle.VirtualBox -e --accept-package-agreements --accept-source-agreements && _e_vm_run ISO`, X_SHOW the winget command `&& e run <human path> in a vm`, INTENT `x-install`, IS_DESTRUCTIVE true, `_X 'Installs VirtualBox to run virtual machines, then runs %s in one.'`. X_SHOW: the steps joined with ` && `, each starting `VBoxManage`. No screen or KVM checks on Windows.

- [ ] **Step 1: Write the failing tests** (stand-in `VBoxManage` in `$SANDBOX/vboxbin` appends `"$*"` to `$SANDBOX/vbox.args`; on Windows `_winpath` without cygpath returns the path unchanged)

```bash
vbox() { PATH="$SANDBOX/vboxbin:$PATH" E_OS=windows E_PROC_MEMINFO="$SANDBOX/meminfo" FAKE_NPROC=8 "$@"; }
check '[[ "$(vbox vm run nixos.iso in a vm)" == "VBoxManage createvm --name nixos --ostype Linux_64 --basefolder $HOME/VMs --register && VBoxManage modifyvm nixos --memory 4096 --cpus 4 --firmware efi "* ]]' "Windows: a VirtualBox vm"
check '[[ "$(vbox vm run nixos.iso in a vm)" == *"--type dvddrive --medium $HOME/Downloads/nixos.iso && VBoxManage startvm nixos" ]]' "Windows: boots the ISO"
check '[[ "$(E_OS=windows vm run nixos.iso in a vm)" == "winget install --id Oracle.VirtualBox -e "*"&& "* ]]' "Windows: no VirtualBox installs it first"
vbox vmenv run run nixos.iso in a vm >/dev/null
check 'grep -q "^createvm --name nixos" "$SANDBOX/vbox.args" && grep -q "^startvm nixos" "$SANDBOX/vbox.args"' "Windows: the steps run"
mkdir -p "$HOME/VMs/nixos"; touch "$HOME/VMs/nixos/nixos.vbox"
check '[[ "$(vbox vm start the nixos vm)" == *"--medium emptydrive && VBoxManage startvm nixos" ]]' "Windows: start without the ISO"
check '[[ "$(vbox vm delete the nixos vm)" == "VBoxManage unregistervm nixos --delete"* ]]' "Windows: delete"
```

And in `tests/windows.sh` (real Windows, where VirtualBox may or may not be installed):

```bash
WISO="$(mktemp -d)/test.iso"; head -c 4096 /dev/zero > "$WISO"
check '[[ "$(run -n run "$WISO" in a vm </dev/null)" == *@(Oracle.VirtualBox|"VBoxManage createvm")* ]]' "a vm on Windows: VirtualBox"
```
(`shopt -s extglob` at the top of tests/windows.sh if it isn't on.)

- [ ] **Step 2: Run them and see them fail**
- [ ] **Step 3: Write `_e_vbox`, `_e_vbox_steps` and the Windows branches**
- [ ] **Step 4: Run the whole suite** — Expected: `0 failed`.
- [ ] **Step 5: Commit** — message "Virtual machines on Windows use VirtualBox".

### Task 5: The new sentences and messages in every language

**Files:**
- Modify: `/home/user/e-ultra-/lib/lang/{zh,hi,es,fr,ar,bn,pt,ru,ur,ko}.sh` (TR: every new message; E_DICT: words for "virtual machine", "try", and what else the sentences below need)
- Test: `/home/user/e-ultra-/tests/run.sh`

- [ ] **Step 1: Write the failing tests** (each must pick the QEMU line for nixos.iso, or the question for try)

```bash
while IFS='|' read -r vl vq; do
  check '[[ "$(E_LANG=$vl vm "$vq")" =~ ^(qemu-system-x86_64|e\ run\ ).*nixos\.iso ]]' "vm in $vl: $vq"
done <<'VMS'
es|ejecuta nixos.iso en una máquina virtual
es|prueba nixos.iso
pt|roda nixos.iso numa máquina virtual
pt|experimenta nixos.iso
fr|lance nixos.iso dans une machine virtuelle
fr|essaie nixos.iso
ru|запусти nixos.iso в виртуальной машине
ru|попробуй nixos.iso
zh|在虚拟机里运行 nixos.iso
zh|试试 nixos.iso
hi|nixos.iso को वर्चुअल मशीन में चलाओ
hi|nixos.iso आज़माओ
ur|nixos.iso کو ورچوئل مشین میں چلاؤ
ur|nixos.iso آزماؤ
ar|شغل nixos.iso في آلة افتراضية
ar|جرب nixos.iso
bn|nixos.iso ভার্চুয়াল মেশিনে চালাও
bn|nixos.iso চালিয়ে দেখো
ko|nixos.iso 가상 머신에서 실행해
ko|nixos.iso 써 봐
VMS
```

- [ ] **Step 2: Run them and see them fail**
- [ ] **Step 3: Add the E_DICT words and the TR messages** (new TR entries go before `\n  [__help__]=`, single-quoted, `'` written `'\''`)
- [ ] **Step 4: Run the suite and the translation check**

Run: `setsid -w bash tests/run.sh 2>&1 | tail -5; python3 /tmp/claude-0/s/532498306572/scratchpad/i18n/missing.py`
Expected: `0 failed`; missing.py reports 0 missing.

- [ ] **Step 5: Commit** — message "Virtual machines in every language".

### Task 6: The e os plugin gets the ISO

**Files:**
- Modify: `/home/user/e-os/base/usr/share/e-ultra/plugins/e-os.sh`
- Test: `/home/user/e-os/tests/run.sh`
- Modify: `/home/user/e-os/README.md` (a section: e ultra 2.0 or newer, copy the plugin to `~/.config/e-ultra/plugins/`, `e get e os`, the token while the repo is private)

**Interfaces:**
- Consumes: e's `SELF` (falls back to `e` on PATH), `_xdg` when defined (else `$HOME/Downloads`), and from e ultra Task 3, the sentence `try FILE`.
- Produces:
  - `_eos_token` → a token: `gh auth token` when it works, else `${XDG_CONFIG_HOME:-$HOME/.config}/e-ultra/e-os-token`, else asks once (hidden when stdin is a terminal) with how to make one (github.com/settings/personal-access-tokens/new, read-only Contents of kalshux/E-os) and saves it with `umask 077`.
  - `_eos_assets JSON_FILE` → `ID SIZE NAME` lines: each `"url": ".../releases/assets/ID"` pairs with the next `"name"` and `"size"` (works on compact and indented JSON).
  - `_eos_get_iso` → fetches `${E_OS_API:-https://api.github.com}/repos/kalshux/E-os/releases/tags/latest`; downloads `e-os-x86_64.iso.sha256`; skips the ISO if `e-os-x86_64.iso` already matches; else downloads to `e-os-x86_64.iso.part` with `curl -fL -C -` (no curl call when the part already has the asset's size; deleted when bigger), checks it, renames it; a failed check deletes the part and says "The download was damaged, so e deleted it. Run this again to download it again." Then runs `"${SELF:-e}" try <the ISO>`. A failed release fetch with a saved token deletes the token file and says so.
- Rules: on the live USB (`${E_OS_LIVE_MARK:-/run/archiso}` exists) `install e os` still starts the installer. Anywhere else, `install e os`, `install e os on this computer`, `get e os`, `download e os`, `try e os` (also with `e-os`/`eos`) set CMD `_eos_get_iso`, INTENT `plugin-eos-get`, IS_DESTRUCTIVE true, X_SHOW `curl -L -C - … e-os-x86_64.iso && sha256sum -c e-os-x86_64.iso.sha256 && e try ~/Downloads/e-os-x86_64.iso`, E_PLUGIN_WHY "Downloads the newest e os ISO into Downloads, checks it, then asks: a virtual machine, or a USB stick?". The desktop, gaming and coding rules only answer on e os (`${E_OS_SHARE:-/usr/share/e-os}/lib.sh` exists).
- e ultra side (public): in `e`, `X_SHOW=""; X_DIR="."` moves above `_plugins_run`, so a plugin can set the line e shows; README's plugin section says so.

- [ ] **Step 1: Write the failing tests** (real curl on a `file://` API: `$T/api/repos/kalshux/E-os/releases/tags/latest` holds a release JSON listing asset 11 `e-os-x86_64.iso` (a 64 KiB test file) and 12 `e-os-x86_64.iso.sha256`; `assets/11` and `assets/12` hold them; a stand-in `gh` whose `auth token` fails unless `FAKE_GH_TOKEN` is set; a stand-in `e` that writes its args to `$T/e.args`)

```bash
get() { E_OS_API="file://$T/api" HOME="$T/home" XDG_CONFIG_HOME="$T/home/.config" PATH="$T/getbin:$PATH" bash -c "source $PLUGIN; _eos_get_iso" ; }
out="$(echo tok123 | get 2>&1)"
has "get e os asks for a token once" "$out" "personal-access-tokens"
[[ "$(stat -c %a "$T/home/.config/e-ultra/e-os-token")" == 600 ]] && ok || bad "the token only its owner can read"
cmp -s "$T/home/Downloads/e-os-x86_64.iso" "$T/api/repos/kalshux/E-os/releases/assets/11" && ok || bad "the ISO is downloaded"
[[ "$(cat "$T/e.args")" == "try $T/home/Downloads/e-os-x86_64.iso" ]] && ok || bad "then e asks VM or USB"
hasnt "the saved token is used next time" "$(get 2>&1 </dev/null)" "personal-access-tokens"
rm "$T/home/Downloads/e-os-x86_64.iso"; head -c 1000 "$T/api/repos/kalshux/E-os/releases/assets/11" > "$T/home/Downloads/e-os-x86_64.iso.part"
get >/dev/null 2>&1; cmp -s "$T/home/Downloads/e-os-x86_64.iso" "$T/api/repos/kalshux/E-os/releases/assets/11" && ok || bad "a cut-off download is finished"
rm "$T/home/Downloads/e-os-x86_64.iso"; head -c 65536 /dev/urandom > "$T/home/Downloads/e-os-x86_64.iso.part"
has "a damaged download is deleted" "$(get 2>&1)" "damaged"
[[ ! -e "$T/home/Downloads/e-os-x86_64.iso.part" ]] && ok || bad "the damaged part is gone"
mv "$T/api/repos/kalshux/E-os/releases/tags/latest" "$T/latest.json"
has "a token that doesn't work is forgotten" "$(get 2>&1)" "forgot"
[[ ! -e "$T/home/.config/e-ultra/e-os-token" ]] && ok || bad "the bad token file is gone"
mv "$T/latest.json" "$T/api/repos/kalshux/E-os/releases/tags/latest"
FAKE_GH_TOKEN=ghtok get >/dev/null 2>&1 </dev/null && [[ ! -e "$T/home/.config/e-ultra/e-os-token" ]] && ok || bad "gh's token is used without asking"
# the rules, with the file's plugin() helper
has "plugin get e os" "$(E_OS_LIVE_MARK=/nonexistent plugin 'get e os')" "_eos_get_iso | plugin-eos-get"
has "plugin install e os off the USB" "$(E_OS_LIVE_MARK=/nonexistent plugin 'install e os')" "_eos_get_iso"
has "plugin install e os on the USB" "$(E_OS_LIVE_MARK=$T plugin 'install e os')" "sudo e-os-install"
has "plugin try e os" "$(E_OS_LIVE_MARK=/nonexistent plugin 'try e-os')" "_eos_get_iso"
has "plugin desktops only on e os" "$(E_OS_SHARE=/nonexistent plugin 'install the gnome desktop')" "no match"
```

- [ ] **Step 2: Run them and see them fail** — `cd /home/user/e-os && bash tests/run.sh 2>&1 | tail -15`
- [ ] **Step 3: Write `_eos_token`, `_eos_assets`, `_eos_get_iso` and the rules; move the X_SHOW reset in e ultra's `e` with a test there** (`check` that a plugin's X_SHOW is the → line)
- [ ] **Step 4: Run both suites** — Expected: e os `0 failed`; e ultra `0 failed`.
- [ ] **Step 5: Commit both** — E-os "Get the e os ISO from any computer with e ultra"; e ultra "Plugins can set the command line e shows".

### Task 7: The app's "Try an ISO…" button

**Files:**
- Modify: `/home/user/e-os/app/src/main.c`

**Interfaces:**
- Consumes: `run_e(App *, const char *)`; e ultra Task 3's `try FILE`.
- Produces: `on_try_iso` (a `GtkFileDialog` titled "Try an ISO", starting in the Downloads folder, filter "ISO files" with suffix `iso`) and `on_iso_chosen` (cancel does nothing; a choice runs `try <path>`). The button goes in the System row, before Restart.

- [ ] **Step 1: Build it** — `cd /home/user/e-os && meson setup /tmp/claude-0/s/532498306572/scratchpad/appbuild app --werror --wipe && meson compile -C /tmp/claude-0/s/532498306572/scratchpad/appbuild` (if the GTK 4, libadwaita and VTE headers can't be installed here, CI's app job is the build check). Expected: no warnings, no errors.
- [ ] **Step 2: Commit** — message "The app can try an ISO".

### Task 8: Docs, checks, push

**Files:**
- Modify: `/home/user/e-ultra-/README.md` (a "Trying an ISO" section after "Writing an ISO to a USB drive"), `/home/user/e-ultra-/packaging/notes/2.0.md` (New: the sentences; Fixes: none)

- [ ] **Step 1: Full checks** — e ultra: `setsid -w bash tests/run.sh` (0 failed), the bare-PATH run in the background (0 failed), `shellcheck -S warning -s bash e lib/*.sh tests/run.sh tests/windows.sh hooks.example.sh` (no output), missing.py (0). e os: `bash tests/run.sh` (0 failed).
- [ ] **Step 2: Commit and push both repos** — e ultra "Docs: trying an ISO"; push with the retry loop; then E-os.
- [ ] **Step 3: CI** — `gh api repos/kalshux/e-ultra-/actions/runs?per_page=4` and E-os's: every job `success`.
