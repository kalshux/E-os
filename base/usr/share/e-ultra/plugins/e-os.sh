#!/usr/bin/env bash
# e os plugin for e ultra: desktops, gaming, coding and the installer.
# shellcheck disable=SC2034  # CMD, INTENT, IS_DESTRUCTIVE and E_PLUGIN_WHY are read by e

e_plugin_eos() {
  local d id
  case "$I" in
    "install e os"|"install e-os"|"install eos"|"install e os on this computer")
      if [[ -d /run/archiso ]]; then
        CMD="sudo e-os-install"; INTENT=plugin-eos-install; IS_DESTRUCTIVE=true
        E_PLUGIN_WHY="Starts the e os installer. It asks a few questions before it changes anything."
      else
        CMD="echo '  You are already on e os. The installer runs from the e os USB.'"; INTENT=plugin-eos-info
        E_PLUGIN_WHY="The installer only runs from the live USB."
      fi
      return 0 ;;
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
