#!/usr/bin/env bash
# Runs inside an Arch container (see .github/workflows/image.yml):
# checks package names, builds the e os packages, then the live USB image.
#   iso/ci.sh <output folder>
set -euo pipefail
cd "$(dirname "$0")/.."
OUT="$(realpath -m "${1:-out}")"
OWNER="$(stat -c %u:%g .)"   # the files go back to whoever checked them out

echo "::group::Tools"
sed -i '/^#\[multilib\]/,/^#Include/ s/^#//' /etc/pacman.conf
grep -q '^\[multilib\]' /etc/pacman.conf || printf '\n[multilib]\nInclude = /etc/pacman.d/mirrorlist\n' >> /etc/pacman.conf
pacman -Syu --noconfirm --needed archiso base-devel git meson ninja gtk4 libadwaita vte4 >/dev/null
echo "::endgroup::"

echo "::group::Package names"
missing=""
while read -r p; do
  pacman -Si "$p" >/dev/null 2>&1 || pacman -Sgq "$p" >/dev/null 2>&1 || missing+=" $p"
done < <(iso/package-names.sh)
if [[ -n "$missing" ]]; then
  echo "::error::These packages aren't in the Arch repos (renamed?):$missing"
  exit 1
fi
echo "All package names exist."
echo "::endgroup::"

echo "::group::e os packages"
id builder >/dev/null 2>&1 || useradd -m builder
PKGS=/tmp/e-os-pkgs; rm -rf "$PKGS"; mkdir -p "$PKGS"
chown -R builder "$PWD" "$PKGS"
for p in e-ultra e-os-base e-os-app; do
  # -d: e-ultra isn't in the Arch repos, and the build tools were installed above
  (cd "packages/$p" && runuser -u builder -- env PKGDEST="$PKGS" makepkg -d --noconfirm --cleanbuild)
done
ls -l "$PKGS"
echo "::endgroup::"

echo "::group::Image"
bash iso/build.sh "$PKGS" "$OUT"
cd "$OUT"
for f in e-os-*.iso; do mv "$f" e-os-x86_64.iso; done
sha256sum e-os-x86_64.iso > e-os-x86_64.iso.sha256
chown -R "$OWNER" "$OUT" "$OLDPWD"
echo "::endgroup::"
