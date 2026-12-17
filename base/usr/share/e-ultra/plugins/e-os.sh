#!/usr/bin/env bash
# e os plugin for e ultra. On any computer: "get e os" downloads the e os ISO,
# checks it, then asks whether to run it in a virtual machine or put it on a
# USB stick. On e os: desktops, gaming, coding and the installer.
# shellcheck disable=SC2034  # CMD, INTENT, IS_DESTRUCTIVE, X_SHOW and E_PLUGIN_WHY are read by e

_EOS_REPO=kalshux/E-os
_EOS_ISO=e-os-x86_64.iso

e_plugin_eos() {
  local d id dl
  case "$I" in
    "install e os"|"install e-os"|"install eos"|"install e os on this computer")
      if [[ -e "${E_OS_LIVE_MARK:-/run/archiso}" ]]; then
        CMD="sudo e-os-install"; INTENT=plugin-eos-install; IS_DESTRUCTIVE=true
        E_PLUGIN_WHY="Starts the e os installer. It asks a few questions before it changes anything."
        return 0
      fi
      _eos_get_rule; return 0 ;;
    "get e os"|"get e-os"|"get eos"|"download e os"|"download e-os"|"download eos"|"try e os"|"try e-os"|"try eos")
      _eos_get_rule; return 0 ;;
  esac
  # the rest is for e os itself
  [[ -f "${E_OS_SHARE:-/usr/share/e-os}/lib.sh" ]] || return 0
  case "$I" in
    "set up gaming"|"setup gaming"|"set up for gaming"|"set up my computer for gaming")
      CMD="e-os-setup gaming"; INTENT=plugin-eos-setup; IS_DESTRUCTIVE=true
      E_PLUGIN_WHY="Installs Steam, GameMode, MangoHud, 32-bit graphics drivers and game fonts."
      return 0 ;;
    "set up coding"|"setup coding"|"set up for coding"|"set up my computer for coding"|"set up programming")
      CMD="e-os-setup coding"; INTENT=plugin-eos-setup; IS_DESTRUCTIVE=true
      E_PLUGIN_WHY="Installs git and build tools, then lets you pick editors, languages and AI helpers."
      return 0 ;;
    "gaming mode on"|"turn on gaming mode"|"gaming mode"|"enable gaming mode")
      CMD="e-os-gamemode on"; INTENT=plugin-eos-gamemode
      E_PLUGIN_WHY="Runs the CPU at full speed for games."
      return 0 ;;
    "gaming mode off"|"turn off gaming mode"|"disable gaming mode")
      CMD="e-os-gamemode off"; INTENT=plugin-eos-gamemode
      E_PLUGIN_WHY="Puts the CPU back to its normal speed."
      return 0 ;;
    "list desktops"|"what desktops are there"|"show desktops"|"which desktops can i use")
      CMD="e-os-desktop list"; INTENT=plugin-eos-desktop
      E_PLUGIN_WHY="The desktops e os can install."
      return 0 ;;
  esac
  d=""
  if [[ "$I" =~ ^(change|switch)[[:space:]]+(my[[:space:]]+|the[[:space:]]+)?desktop[[:space:]]+to[[:space:]]+(.+)$ ]]; then d="${BASH_REMATCH[3]}"
  elif [[ "$I" =~ ^(install|use|switch[[:space:]]+to)[[:space:]]+(the[[:space:]]+)?(.+)[[:space:]]+desktop$ ]]; then d="${BASH_REMATCH[3]}"
  fi
  [[ -n "$d" ]] || return 0
  if declare -f desktop_find &>/dev/null || source "${E_OS_SHARE:-/usr/share/e-os}/lib.sh" 2>/dev/null; then
    id="$(desktop_find "$d")" || id=""
  fi
  if [[ -n "$id" ]]; then
    CMD="e-os-desktop $id"; INTENT=plugin-eos-desktop; IS_DESTRUCTIVE=true
    E_PLUGIN_WHY="Installs $(desktop_field "$id" 2), makes it the desktop you log in to, and keeps your files."
  else
    CMD="e-os-desktop list"; INTENT=plugin-eos-desktop
    E_PLUGIN_WHY="e os doesn't know that desktop. These are the ones it can install."
  fi
  return 0
}

_eos_get_rule() {
  local dl; dl="$(_eos_dl)"; dl="${dl/#"$HOME"/\~}"
  CMD="_eos_get_iso"; INTENT=plugin-eos-get; IS_DESTRUCTIVE=true
  X_SHOW="curl -L -C - … $_EOS_ISO && sha256sum -c $_EOS_ISO.sha256 && e try $dl/$_EOS_ISO"
  E_PLUGIN_WHY="Downloads the newest e os ISO into Downloads, checks it, then asks: a virtual machine, or a USB stick?"
}

# ── getting the ISO ───────────────────────────────────────────────────────

_eos_dl() { if declare -f _xdg &>/dev/null; then _xdg DOWNLOAD Downloads; else echo "$HOME/Downloads"; fi; }
_eos_token_file() { echo "${XDG_CONFIG_HOME:-$HOME/.config}/e-ultra/e-os-token"; }
_eos_size() { stat -c %s "$1" 2>/dev/null || wc -c < "$1"; }
_eos_sum() {
  if command -v sha256sum &>/dev/null; then sha256sum "$1"; else shasum -a 256 "$1"; fi | awk '{ print $1 }'
}
_eos_say() { echo -e "  ${CY:-}$*${C0:-}"; }

# _eos_token [nogh]: sets _EOS_TOK to a GitHub token that can read e os, and
# _EOS_FROM to where it came from: gh's login, the saved one, or one you paste
# (saved where only you can read it). "nogh" skips gh's login.
_eos_token() {
  local t="" f; f="$(_eos_token_file)"
  if [[ "${1:-}" != nogh ]] && command -v gh &>/dev/null && t="$(gh auth token 2>/dev/null)" && [[ -n "$t" ]]; then
    _EOS_TOK="$t"; _EOS_FROM=gh; return 0
  fi
  if [[ -s "$f" ]]; then
    read -r t < "$f" || true
    if [[ -n "$t" ]]; then _EOS_TOK="$t"; _EOS_FROM=saved; return 0; fi
  fi
  echo "  e os is private for now, so downloading it needs a GitHub token."
  echo "  Make one at https://github.com/settings/personal-access-tokens/new"
  echo "  with read-only access to the Contents of $_EOS_REPO, then paste it here:"
  t=""
  if [[ -t 0 ]]; then read -rs t || true; echo; else read -r t || true; fi
  t="${t//[[:space:]]/}"
  if [[ -z "$t" ]]; then echo "  No token, so nothing was downloaded."; return 1; fi
  mkdir -p "${f%/*}" && ( umask 077; printf '%s\n' "$t" > "$f" ) && chmod 600 "$f"
  _EOS_TOK="$t"; _EOS_FROM=saved
}

# _eos_get URL FILE [TYPE] [resume]: downloads with the token, which goes to
# curl on its standard input, so other users can't see it in the process list
_eos_get() {
  local how=(-sS)
  [[ "${4:-}" == resume ]] && how=(-# -C -)
  printf 'header = "Authorization: Bearer %s"\n' "$_EOS_TOK" |
    curl -fL --retry 2 "${how[@]}" -K - -H "Accept: ${3:-application/vnd.github+json}" -o "$2" "$1"
}

# _eos_assets JSON_FILE: "ID SIZE NAME" for each file of a GitHub release
_eos_assets() {
  grep -oE '"(url|name)": *"[^"]*"|"size": *[0-9]+' "$1" | awk '
    function done_() { if (id != "" && name != "" && size != "") print id, size, name }
    /^"url"/ {
      if (match($0, /\/releases\/assets\/[0-9]+"/)) { done_(); id = substr($0, RSTART + 17, RLENGTH - 18); name = ""; size = "" }
      next
    }
    /^"name"/ && id != "" && name == "" { sub(/^"name": *"/, ""); sub(/"$/, ""); name = $0; next }
    /^"size"/ && id != "" && size == "" { sub(/^"size": */, ""); size = $0; next }
    END { done_() }'
}

# _eos_get_iso: the newest e os ISO into Downloads, checked, then "e try" on it
_eos_get_iso() {
  local api="${E_OS_API:-https://api.github.com}" dl json rc=0 id size name iso_id="" iso_size="" sum_id="" want part f
  local -; set +f   # e matches with globbing off
  dl="$(_eos_dl)"
  mkdir -p "$dl" || return 1
  json="$(mktemp)" || return 1
  _eos_token || { rm -f "$json"; return 1; }
  _eos_get "$api/repos/$_EOS_REPO/releases/tags/latest" "$json" || rc=$?
  if (( rc == 22 || rc == 37 )) && [[ "$_EOS_FROM" == gh ]]; then
    # your gh login can't see e os: a token can
    _eos_token nogh || { rm -f "$json"; return 1; }
    rc=0; _eos_get "$api/repos/$_EOS_REPO/releases/tags/latest" "$json" || rc=$?
  fi
  if (( rc )); then
    rm -f "$json"
    if (( rc == 22 || rc == 37 )); then
      rm -f "$(_eos_token_file)"
      _eos_say "GitHub didn't accept the token, so e forgot it. Run this again to enter a new one."
    else
      _eos_say "e couldn't reach GitHub. Check the internet connection, then try again."
    fi
    return 1
  fi
  while read -r id size name; do
    case "$name" in
      "$_EOS_ISO") iso_id="$id"; iso_size="$size" ;;
      "$_EOS_ISO.sha256") sum_id="$id" ;;
    esac
  done < <(_eos_assets "$json")
  rm -f "$json"
  if [[ -z "$iso_id" || -z "$sum_id" ]]; then
    _eos_say "The newest e os build has no ISO yet. Try again in a while."; return 1
  fi
  if ! _eos_get "$api/repos/$_EOS_REPO/releases/assets/$sum_id" "$dl/$_EOS_ISO.sha256" application/octet-stream; then
    _eos_say "e couldn't download the checksum. Try again in a while."; return 1
  fi
  read -r want _ < "$dl/$_EOS_ISO.sha256" || true
  if [[ ! "$want" =~ ^[0-9a-f]{64}$ ]]; then
    _eos_say "The checksum file is damaged. Try again in a while."; return 1
  fi
  if [[ -f "$dl/$_EOS_ISO" && "$(_eos_sum "$dl/$_EOS_ISO")" == "$want" ]]; then
    echo "  You already have the newest e os ISO."
  else
    # a cut-off download has the build's checksum in its name: one from an
    # older build can't be finished with this one's bytes, so it goes
    part="$dl/$_EOS_ISO.${want:0:12}.part"
    for f in "$dl/$_EOS_ISO".part "$dl/$_EOS_ISO".*.part; do
      if [[ -f "$f" && "$f" != "$part" ]]; then rm -f -- "$f"; fi
    done
    if [[ -f "$part" ]] && (( $(_eos_size "$part") > iso_size )); then rm -f "$part"; fi
    if [[ ! -f "$part" ]] || (( $(_eos_size "$part") < iso_size )); then
      echo "  Downloading e os ($(( iso_size / 1048576 )) MB)..."
      if ! _eos_get "$api/repos/$_EOS_REPO/releases/assets/$iso_id" "$part" application/octet-stream resume; then
        _eos_say "The download stopped. Run this again to pick up where it left off."; return 1
      fi
    fi
    if [[ "$(_eos_sum "$part")" != "$want" ]]; then
      rm -f "$part"
      _eos_say "The download was damaged, so e deleted it. Run this again to download it again."; return 1
    fi
    mv -f "$part" "$dl/$_EOS_ISO"
  fi
  if [[ -n "${SELF:-}" && -f "${SELF:-}" ]]; then bash "$SELF" try "$dl/$_EOS_ISO"; else e try "$dl/$_EOS_ISO"; fi
}
