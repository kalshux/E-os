#!/usr/bin/env bash
# e os tests. They run anywhere with bash: everything is a dry run.
#   tests/run.sh
set -uo pipefail
cd "$(dirname "$0")/.."
ROOT="$PWD"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
export E_OS_SHARE="$ROOT/base/usr/share/e-os" E_OS_DRY=1 PATH="$ROOT/base/usr/bin:$PATH"
pass=0 fail=0

ok()  { pass=$((pass+1)); }
bad() { fail=$((fail+1)); printf 'FAIL: %s\n' "$1"; [[ -n "${2:-}" ]] && printf '%s\n' "$2" | tail -15 | sed 's/^/      /'; }

# has NAME OUTPUT TEXT...: every TEXT is in OUTPUT
has() {
  local n="$1" out="$2" w; shift 2
  for w in "$@"; do [[ "$out" == *"$w"* ]] || { bad "$n: missing \"$w\"" "$out"; return; }; done
  ok
}
# hasnt NAME OUTPUT TEXT...: no TEXT is in OUTPUT
hasnt() {
  local n="$1" out="$2" w; shift 2
  for w in "$@"; do [[ "$out" != *"$w"* ]] || { bad "$n: should not have \"$w\"" "$out"; return; }; done
  ok
}

# ── lint ─────────────────────────────────────────────────────────────────
if command -v shellcheck >/dev/null; then
  if out="$(shellcheck -x -S warning installer/e-os-install base/usr/bin/* base/usr/share/e-os/lib.sh \
            base/usr/share/e-os/shell/e.bash base/usr/share/e-ultra/plugins/e-os.sh iso/build.sh iso/ci.sh iso/package-names.sh 2>&1)"; then ok
  else bad "shellcheck" "$out"; fi
fi
for f in installer/e-os-install base/usr/bin/* iso/*.sh; do
  if bash -n "$f" 2>/dev/null; then ok; else bad "syntax: $f"; fi
done

# ── hardware ─────────────────────────────────────────────────────────────
# shellcheck source=base/usr/share/e-os/lib.sh
source "$E_OS_SHARE/lib.sh"
has "gpu nvidia" "$(E_OS_GPU='VGA: NVIDIA Corporation AD104' gpu_packages)" nvidia-open-dkms
hasnt "gpu nvidia isn't amd" "$(E_OS_GPU='VGA: NVIDIA Corporation AD104' gpu_packages)" radeon intel
has "gpu amd" "$(E_OS_GPU='VGA: Advanced Micro Devices, Inc. [AMD/ATI] Navi 23' gpu_packages)" vulkan-radeon
has "gpu intel" "$(E_OS_GPU='VGA: Intel Corporation Alder Lake' gpu_packages)" vulkan-intel
hasnt "gpu intel only" "$(E_OS_GPU='VGA: Intel Corporation Alder Lake' gpu_packages)" radeon nvidia
has "gpu hybrid" "$(E_OS_GPU=$'VGA: Intel Corporation UHD\n3D: NVIDIA Corporation GA107' gpu_packages)" vulkan-intel nvidia-utils
[[ "$(E_OS_CPU='vendor_id : AuthenticAMD' cpu_microcode)" == amd-ucode ]] && ok || bad "microcode amd"
[[ "$(E_OS_CPU='vendor_id : GenuineIntel' cpu_microcode)" == intel-ucode ]] && ok || bad "microcode intel"
[[ "$(desktop_find 'KDE Plasma')" == plasma ]] && ok || bad "desktop_find kde plasma"
[[ "$(desktop_find 'the hyprland desktop')" == hyprland ]] && ok || bad "desktop_find hyprland"
desktop_find 'windows 95' >/dev/null && bad "desktop_find unknown" || ok

# ── installer ────────────────────────────────────────────────────────────
printf '[options]\n#ParallelDownloads = 5\n#Color\n\n[core]\nInclude = /etc/pacman.d/mirrorlist\n\n#[multilib]\n#Include = /etc/pacman.d/mirrorlist\n' > "$T/pacman.conf"
install_run() {
  env E_OS_PACCONF="$T/pacman.conf" E_OS_DISKS="/dev/nvme0n1 512G Samsung SSD;/dev/sda 1T WD Blue" \
    E_OS_DISK=/dev/nvme0n1 E_OS_KEYMAP=us E_OS_LANG=en E_OS_TZ=Europe/Berlin E_OS_DESKTOP=plasma E_OS_EXTRAS= \
    E_OS_KERNEL=zen E_OS_USER=sam E_OS_PASSWORD=secret123 E_OS_HOSTNAME=box E_OS_FIRMWARE=uefi \
    E_OS_GPU="VGA: Intel Corporation UHD" E_OS_CPU=GenuineIntel E_OS_YES=1 "$@" bash installer/e-os-install </dev/null 2>&1
}

out="$(install_run)"
has "install uefi nvme" "$out" "sgdisk -n1:0:+1G -t1:ef00" "mkfs.fat -F32 -n EFI /dev/nvme0n1p1" "mkfs.btrfs -f -L e-os /dev/nvme0n1p2" \
  "subvolume create /mnt/@home" "subvol=@,compress=zstd:1" "/dev/nvme0n1p1 /mnt/boot" "bootctl install" \
  "loader/entries/e-os.conf" "linux-zen " "intel-ucode" "plasma-desktop" "e-ultra e-os-base" "e-os-desktop --no-install --user sam plasma" \
  "useradd -m -G wheel -s /bin/bash sam" "en_US.UTF-8" "e os is installed."
hasnt "install doesn't show the password" "$out" secret123
hasnt "install uefi has no grub" "$out" grub-install nvidia

out="$(install_run E_OS_DISK=/dev/sda E_OS_FIRMWARE=bios E_OS_KERNEL=lts)"
has "install bios sata" "$out" "sgdisk -n1:0:+1M -t1:ef02" "mkfs.btrfs -f -L e-os /dev/sda2" "grub-install --target=i386-pc /dev/sda" \
  "grub-mkconfig" "linux-lts " " grub "
hasnt "install bios has no efi" "$out" "mkfs.fat" "bootctl"

out="$(install_run E_OS_KERNEL=linux E_OS_GPU="3D: NVIDIA Corporation GA107" E_OS_EXTRAS="gaming coding")"
has "install nvidia + extras" "$out" " linux " "nvidia-open-dkms" "linux-headers" "e-os-setup gaming" "e-os-setup coding"

out="$(install_run E_OS_LANG=ko E_OS_KEYMAP=de-latin1)"
has "install language" "$out" "ko_KR.UTF-8" "Keyboard     de-latin1"
# noto-fonts has no Chinese or Korean: without these, the desktop shows empty boxes
has "install chinese gets its fonts" "$(install_run E_OS_LANG=zh)" "noto-fonts-cjk" "zh_CN.UTF-8"
has "install korean gets its fonts" "$out" "noto-fonts-cjk"
hasnt "install english needs no cjk fonts" "$(install_run)" "noto-fonts-cjk"
hasnt "install console needs no fonts" "$(install_run E_OS_LANG=zh E_OS_DESKTOP=none)" "noto-fonts-cjk"
printf 'LANG=ko_KR.UTF-8\n' > "$T/locale.conf"
[[ "$(E_OS_LANG='' E_OS_LOCALE_CONF="$T/locale.conf" desktop_packages sway)" == *noto-fonts-cjk* ]] && ok || bad "a desktop added later gets the language's fonts"

for id in $(desktop_ids); do
  out="$(install_run E_OS_DESKTOP="$id")"
  if [[ "$out" == *"e os is installed."* ]]; then ok; else bad "install desktop $id" "$out"; fi
  if [[ "$id" == none ]]; then hasnt "install none has no desktop packages" "$out" "e-os-app" "mesa"
  else has "install $id packages" "$out" "$(desktop_field "$id" 4 | cut -d' ' -f1)" "e-os-app"; fi
done

# answers the installer must refuse, before it touches anything
for bad_answer in "E_OS_DISK=/dev/sdz" "E_OS_DESKTOP=windows" "E_OS_KERNEL=hurd" "E_OS_USER=Root" "E_OS_USER=root" \
                  "E_OS_TZ=Mars/Base" "E_OS_TZ=../../etc/passwd" "E_OS_HOSTNAME=-bad-" "E_OS_EXTRAS=mining" "E_OS_LANG=xx"; do
  out="$(install_run "$bad_answer")"; rc=$?
  if [[ $rc -ne 0 && "$out" != *wipefs* ]]; then ok; else bad "installer refuses $bad_answer (rc=$rc)" "$out"; fi
done

# no disks at all
out="$(install_run E_OS_DISKS= E_OS_DISK=)"; rc=$?
[[ $rc -ne 0 && "$out" == *"No disk"* ]] && ok || bad "installer with no disks" "$out"

# typed answers through the menus (no E_OS_ variables for these)
out="$(printf '2\n1\nEurope/Paris\n1\n/dev/nvme0n1\n9\n4\n1\nalex\npw\npw\n\n' | env -u E_OS_YES \
  E_OS_PACCONF="$T/pacman.conf" E_OS_DISKS="/dev/nvme0n1 512G Samsung SSD;/dev/sda 1T WD Blue" E_OS_FIRMWARE=uefi \
  E_OS_GPU=intel E_OS_CPU=x bash installer/e-os-install 2>&1)"
# the last "Type yes" gets an empty line, so it must stop without changing anything
has "menus" "$out" "Keyboard     uk" "Time zone    Europe/Paris" "Desktop" "Stopped. Nothing was changed."
hasnt "menus stop before the disk" "$out" wipefs

out="$(printf '1\n1\n\n1\n/dev/sda\n' | env E_OS_PACCONF="$T/pacman.conf" E_OS_DISKS="/dev/nvme0n1 512G Samsung SSD;/dev/sda 1T WD Blue" \
  bash installer/e-os-install 2>&1)"; rc=$?
[[ $rc -ne 0 && "$out" == *"didn't match"* && "$out" != *wipefs* ]] && ok || bad "disk name must be typed to confirm" "$out"

out="$(printf '1\n1\n\n1\n/dev/nvme0n1\n11\n1\n1\nsam\npw\npw\n\nyes\n' | env -u E_OS_YES E_OS_PACCONF="$T/pacman.conf" \
  E_OS_DISKS="/dev/nvme0n1 512G Samsung SSD" E_OS_FIRMWARE=uefi E_OS_GPU=intel E_OS_CPU=x bash installer/e-os-install 2>&1)"
has "menus to the end" "$out" "Desktop      None" "wipefs -af /dev/nvme0n1" "e os is installed." "Computer     e-os"

# ── desktop tool ─────────────────────────────────────────────────────────
out="$(E_OS_HOME="$T/home" e-os-desktop --user sam hyprland 2>&1)"
has "desktop hyprland" "$out" "pacman -S --needed --noconfirm hyprland" "greetd"
out="$(e-os-desktop --no-install --user sam xfce 2>&1)"
has "desktop xfce" "$out" "lightdm.service"; hasnt "desktop --no-install" "$out" "pacman -S"
e-os-desktop beos >/dev/null 2>&1 && bad "desktop unknown" || ok
has "desktop list" "$(e-os-desktop list)" plasma gnome hyprland none

# ── e ultra plugin ───────────────────────────────────────────────────────
plugin() {
  ( I="$1"; CMD="" INTENT=""
    # shellcheck source=base/usr/share/e-ultra/plugins/e-os.sh
    source "$ROOT/base/usr/share/e-ultra/plugins/e-os.sh"
    e_plugin_eos; if [[ -n "$CMD" ]]; then printf '%s | %s\n' "$CMD" "$INTENT"; else echo "no match"; fi )
}
has "plugin gaming" "$(plugin 'set up gaming')" "e-os-setup gaming"
has "plugin coding" "$(plugin 'set up coding')" "e-os-setup coding"
has "plugin change desktop" "$(plugin 'change desktop to kde plasma')" "e-os-desktop plasma"
has "plugin use desktop" "$(plugin 'use the sway desktop')" "e-os-desktop sway"
has "plugin unknown desktop" "$(plugin 'change desktop to beos')" "e-os-desktop list"
has "plugin gaming mode" "$(plugin 'turn on gaming mode')" "e-os-gamemode on"
has "plugin other words" "$(plugin 'how much ram')" "no match"

# ── image ────────────────────────────────────────────────────────────────
for p in packages/*/PKGBUILD; do
  if (source "$p" && [[ -n "$pkgname" && -n "$pkgver" ]] && declare -f package >/dev/null); then ok; else bad "PKGBUILD: $p"; fi
done
grep -qx 'e-ultra' iso/packages.extra && ok || bad "iso has e-ultra"
grep -qx 'e-os-base' iso/packages.extra && ok || bad "iso has e-os-base"

# ── boot check (tests/boot.sh), with a stand-in for the virtual machine ──
U=iso/airootfs/etc/systemd/system
[[ -f $U/e-os-booted.service && -L $U/multi-user.target.wants/e-os-booted.service ]] && ok || bad "live image says when it has booted"
grep -q 'ConditionVirtualization=vm' $U/e-os-booted.service 2>/dev/null && ok || bad "boot note only in a virtual machine"
grep -q 'tests/boot.sh' .github/workflows/image.yml && ok || bad "CI boots the image"
mkdir -p "$T/vm"
fakevm() {  # fakevm WHAT-THE-SERIAL-PORT-GETS
  printf '#!/bin/sh\nfor a; do case "$a" in file:*) printf "%%s\\n" "%s" > "${a#file:}";; esac; done\nexec sleep 30\n' "$1" > "$T/vm/qemu-system-x86_64"
  chmod +x "$T/vm/qemu-system-x86_64"
}
touch "$T/fake.iso"
fakevm "e os booted: e 2.0"
out="$(PATH="$T/vm:$PATH" E_OS_BOOT_POLL=0.2 bash tests/boot.sh "$T/fake.iso" 1 2>&1)" && has "boot: ok" "$out" "e 2.0" || bad "boot: ok" "$out"
fakevm "e os booted: e: command not found"
out="$(PATH="$T/vm:$PATH" E_OS_BOOT_POLL=0.2 bash tests/boot.sh "$T/fake.iso" 1 2>&1)" && bad "boot: e broken" "$out" || has "boot: e broken" "$out" "e ultra"
fakevm "Kernel panic"
out="$(PATH="$T/vm:$PATH" E_OS_BOOT_POLL=0.2 E_OS_BOOT_SECONDS=2 bash tests/boot.sh "$T/fake.iso" 2>&1)" && bad "boot: never" "$out" || has "boot: never" "$out" "didn't finish booting" "Kernel panic"

printf '\n%d passed, %d failed\n' "$pass" "$fail"
[[ $fail -eq 0 ]]
