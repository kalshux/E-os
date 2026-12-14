#!/usr/bin/env bash
# Boots the live USB image in a virtual machine and waits for it to say it has
# started (e-os-booted.service writes one line to the serial port, with the
# version of e ultra). Catches an image that doesn't boot before anyone
# writes it to a USB stick.
#   tests/boot.sh <image> [minutes, default 15]
set -uo pipefail
ISO="${1:?image file}"
WAIT="${E_OS_BOOT_SECONDS:-$(( ${2:-15} * 60 ))}"
POLL="${E_OS_BOOT_POLL:-5}"
LOG="$(mktemp)"
accel=tcg; [[ -w /dev/kvm ]] && accel=kvm
echo "Booting $ISO ($accel, up to ${WAIT}s)"

qemu-system-x86_64 -machine "accel=$accel" -m 2048 -smp 2 -cdrom "$ISO" -boot d \
  -display none -monitor none -serial "file:$LOG" -no-reboot &
vm=$!
trap 'kill "$vm" 2>/dev/null; wait "$vm" 2>/dev/null; rm -f "$LOG"' EXIT

end=$(( SECONDS + WAIT ))
while (( SECONDS < end )); do
  line="$(grep -a 'e os booted:' "$LOG" | tail -n 1)"
  if [[ -n "$line" ]]; then
    echo "$line"
    if [[ "$line" =~ e\ os\ booted:\ e\ [0-9] ]]; then
      echo "It boots, in $SECONDS seconds."; exit 0
    fi
    echo "::error::e os booted, but e ultra didn't run on it."; exit 1
  fi
  kill -0 "$vm" 2>/dev/null || break
  sleep "$POLL"
done
echo "::error::e os didn't finish booting. The last of what it printed:"
tail -n 40 "$LOG" | tr -d '\r' | sed 's/\x1b\[[0-9;?]*[A-Za-z]//g'
exit 1
