#!/usr/bin/env bash
# Builds the e os live USB image. Runs on Arch as root (the GitHub workflow
# does this in an Arch container). Needs archiso, and the e os packages
# already built into a folder of .pkg.tar.zst files.
#   iso/build.sh <folder with packages> <output folder>
set -euo pipefail
cd "$(dirname "$0")/.."
PKGS="$(realpath "${1:?folder with the built e os packages}")"
OUT="$(realpath -m "${2:-out}")"
WORK="${E_OS_WORK:-/tmp/e-os-iso}"
PROFILE="$WORK/profile"
REPO="$WORK/repo"

[[ $EUID -eq 0 ]] || { echo "Run as root." >&2; exit 1; }
rm -rf "$WORK"; mkdir -p "$WORK" "$OUT" "$REPO"

# 1. our packages as a local pacman repo
cp "$PKGS"/*.pkg.tar.zst "$REPO/"
repo-add -q "$REPO/e-os.db.tar.gz" "$REPO"/*.pkg.tar.zst

# 2. Arch's own live profile, with our changes on top
cp -r /usr/share/archiso/configs/releng "$PROFILE"
grep -v '^\s*#' iso/packages.extra | grep -v '^\s*$' >> "$PROFILE/packages.x86_64"
# the installer copies the whole repo onto the new system, so it can install our packages offline too
printf '\n[e-os]\nSigLevel = Optional TrustAll\nServer = file://%s\n' "$REPO" >> "$PROFILE/pacman.conf"
cp -a iso/airootfs/. "$PROFILE/airootfs/"
install -Dm755 installer/e-os-install "$PROFILE/airootfs/usr/local/bin/e-os-install"
mkdir -p "$PROFILE/airootfs/opt"
cp -r "$REPO" "$PROFILE/airootfs/opt/e-os-repo"

# 3. the name: image file, boot menus, and what the live system calls itself
sed -i -e 's/^iso_name=.*/iso_name="e-os"/' \
       -e 's/ARCH_/E_OS_/' \
       -e 's/^iso_publisher=.*/iso_publisher="kalshux <https:\/\/github.com\/kalshux>"/' \
       -e 's/^iso_application=.*/iso_application="e os live USB"/' "$PROFILE/profiledef.sh"
grep -q 'e-os-install' "$PROFILE/profiledef.sh" ||
  sed -i 's|^file_permissions=(|file_permissions=(\n  ["/usr/local/bin/e-os-install"]="0:0:755"|' "$PROFILE/profiledef.sh"
grep -rl 'Arch Linux' "$PROFILE/syslinux" "$PROFILE/efiboot" "$PROFILE/grub" 2>/dev/null |
  xargs -r sed -i -e 's/Arch Linux install medium/e os live USB/g' -e 's/Arch Linux/e os/g'
echo "e-os-live" > "$PROFILE/airootfs/etc/hostname"

# 4. build
mkarchiso -v -w "$WORK/build" -o "$OUT" "$PROFILE"
ls -lh "$OUT"
