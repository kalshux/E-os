#!/usr/bin/env bash
# Shared helpers for the e os scripts.
# E_OS_DRY=1 prints commands instead of running them.
# E_OS_SHARE points somewhere else than /usr/share/e-os (for tests).

E_OS_SHARE="${E_OS_SHARE:-/usr/share/e-os}"
E_OS_LOG="${E_OS_LOG:-/dev/null}"

if [[ -t 1 ]]; then
  _B=$'\033[1m' _D=$'\033[2m' _G=$'\033[32m' _R=$'\033[31m' _Y=$'\033[33m' _P=$'\033[38;5;141m' _0=$'\033[0m'
else
  _B="" _D="" _G="" _R="" _Y="" _P="" _0=""
fi

say()  { printf '  %s\n' "$*"; }
good() { printf '  %s%s%s\n' "$_G" "$*" "$_0"; }
warn() { printf '  %s%s%s\n' "$_Y" "$*" "$_0" >&2; }
die()  { printf '  %s%s%s\n' "$_R" "$*" "$_0" >&2; exit 1; }

# run CMD...: show it, log it, and run it (or only show it in a dry run)
run() {
  printf '   %s→%s %s\n' "$_G" "$_0" "$*"
  printf '%s\n' "$*" >> "$E_OS_LOG" 2>/dev/null || true
  [[ -n "${E_OS_DRY:-}" ]] && return 0
  "$@"
}

# runs as root: through sudo when needed
as_root() {
  if [[ $EUID -eq 0 ]]; then run "$@"; else run sudo "$@"; fi
}

# ask "Question?" → 0 for yes. E_OS_YES=1 answers yes.
ask() {
  [[ -n "${E_OS_YES:-}" ]] && return 0
  local a
  printf '   %s%s%s [y/N] ' "$_Y" "$1" "$_0"
  read -r a || a=""
  [[ "${a,,}" == y* ]]
}

# ── desktops ─────────────────────────────────────────────────────────────
# desktop_field ID N: field N (1 id, 2 name, 3 login screen, 4 packages, 5 names)
desktop_field() {
  local id="$1" n="$2" line f
  while IFS= read -r line; do
    [[ -z "$line" || "$line" == \#* ]] && continue
    IFS='|' read -r -a f <<< "$line"
    local i; for i in "${!f[@]}"; do f[i]="$(echo "${f[i]}" | xargs)"; done
    [[ "${f[0]}" == "$id" ]] && { echo "${f[$((n-1))]}"; return 0; }
  done < "$E_OS_SHARE/desktops.conf"
  return 1
}

desktop_ids() {
  grep -v '^\s*#' "$E_OS_SHARE/desktops.conf" | grep -v '^\s*$' | cut -d'|' -f1 | xargs -n1
}

# desktop_find "kde plasma" → plasma
desktop_find() {
  local want="${1,,}" id names n
  want="$(echo "$want" | sed 's/ desktop$//; s/^the //' | xargs)"
  for id in $(desktop_ids); do
    [[ "$id" == "$want" ]] && { echo "$id"; return 0; }
    names="$(desktop_field "$id" 5)"
    IFS=',' read -r -a n <<< "$names"
    local x; for x in "${n[@]}"; do
      [[ "$(echo "$x" | xargs)" == "$want" ]] && { echo "$id"; return 0; }
    done
  done
  return 1
}

desktop_packages() {
  local p; p="$(desktop_field "$1" 4)"
  [[ "$p" == "-" ]] && return 0
  echo "$p $(grep -v '^\s*#' "$E_OS_SHARE/desktop-common.conf" | xargs) $(lang_fonts)"
}

# lang_fonts: fonts the system language needs that noto-fonts doesn't have.
# The installer sets E_OS_LANG; afterwards the language is in /etc/locale.conf.
lang_fonts() {
  local l="${E_OS_LANG:-}"
  [[ -n "$l" ]] || l="$(sed -n 's/^LANG=//p' "${E_OS_LOCALE_CONF:-/etc/locale.conf}" 2>/dev/null)"
  case "$l" in zh*|ko*|ja*) echo noto-fonts-cjk ;; esac
}

# ── hardware ─────────────────────────────────────────────────────────────
# gpu_packages: drivers for the graphics cards in this computer
gpu_packages() {
  local cards; cards="${E_OS_GPU:-$(lspci 2>/dev/null | grep -Ei 'vga|3d|display')}"
  local out="mesa"
  # whole words only: "Corporation" has "ati" in it
  grep -qiwE 'amd|ati|radeon|amd/ati' <<< "$cards" && out+=" vulkan-radeon lib32-vulkan-radeon lib32-mesa"
  grep -qiw 'intel' <<< "$cards" && out+=" vulkan-intel lib32-vulkan-intel intel-media-driver lib32-mesa"
  grep -qiw 'nvidia' <<< "$cards" && out+=" nvidia-open-dkms nvidia-utils lib32-nvidia-utils"
  echo "$out" | xargs -n1 | awk '!seen[$0]++' | xargs
}

cpu_microcode() {
  local v; v="${E_OS_CPU:-$(grep -m1 vendor_id /proc/cpuinfo 2>/dev/null)}"
  case "$v" in *AMD*) echo amd-ucode ;; *Intel*) echo intel-ucode ;; *) echo "" ;; esac
}

# the person who'll use the desktop (the one who ran sudo, or the first real user)
main_user() {
  if [[ -n "${SUDO_USER:-}" && "$SUDO_USER" != root ]]; then echo "$SUDO_USER"; return; fi
  [[ $EUID -ne 0 ]] && { id -un; return; }
  awk -F: '$3 >= 1000 && $3 < 60000 { print $1; exit }' /etc/passwd
}
