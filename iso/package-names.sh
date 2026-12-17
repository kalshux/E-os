#!/usr/bin/env bash
# Prints every Arch package name e os may install, one per line.
# The image build checks each one with pacman, so a renamed package is caught early.
set -euo pipefail
cd "$(dirname "$0")/.."
S=base/usr/share/e-os
{
  grep -v '^\s*#' "$S/desktops.conf" | grep -v '^\s*$' | cut -d'|' -f4 | tr ' ' '\n'
  grep -v '^\s*#' "$S/desktop-common.conf"
  # the installer's own list, the drivers and the boot loader
  echo base linux linux-zen linux-lts linux-headers linux-zen-headers linux-lts-headers linux-firmware \
    btrfs-progs networkmanager sudo nano bash-completion zram-generator pacman-contrib grub amd-ucode intel-ucode \
    noto-fonts-cjk
  E_OS_SHARE="$PWD/$S" bash -c "source $S/lib.sh; E_OS_GPU='amd intel nvidia' gpu_packages"
  # e-os-setup: gaming, and the coding picks
  echo steam gamemode lib32-gamemode mangohud lib32-mangohud ttf-liberation git base-devel
  sed -n '/^CODING=(/,/^)/p' base/usr/bin/e-os-setup | grep '|' | cut -d'|' -f3 | tr -d '"'
} | xargs -n1 | grep -v -e '^-$' -e '^@' -e '^e-ultra$' -e '^e-os-' | sort -u
