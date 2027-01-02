#!/bin/sh
# Flash the keyboard: wait for its bootloader drive, keep what it runs now, copy the new firmware.
# Run inside the desktop session, where mounting a USB drive needs no password.
D="$HOME/kbd-flash"; NEW="$D/bb9900-zmk.uf2"; LOG="$D/flash.log"; DEV=/dev/disk/by-label/ADM840BOOT
say() { echo "$*"; echo "$(date +%T) $*" >> "$LOG"; }
: > "$LOG"
[ -s "$NEW" ] || { say "FAILED: $NEW is missing"; exit 1; }
[ "$(cat /sys/class/power_supply/axp20x-battery/capacity)" -ge 30 ] || { say "FAILED: battery under 30 %"; exit 1; }
say "WAITING: hold the right Fn key and press the backslash key once. Ctrl+C here cancels."
n=0; while [ ! -e "$DEV" ]; do sleep 1; n=$((n+1)); [ $n -ge 9000 ] && { say "FAILED: no bootloader drive in two and a half hours; nothing was changed"; exit 1; }; done
say "bootloader drive seen"
sleep 1
M=$(udisksctl mount -b "$DEV" 2>>"$LOG" | sed -n 's/.* at \(.*\)$/\1/p' | sed 's/\.$//')
[ -n "$M" ] || M=$(lsblk -no MOUNTPOINT "$DEV")
[ -d "$M" ] || { say "FAILED: could not mount the drive; the keyboard is still in its bootloader, power-cycle the device to leave it"; exit 1; }
grep -q "NRF52840" "$M/INFO_UF2.TXT" || { say "FAILED: $M is not the keyboard's bootloader"; exit 1; }
cp "$M/CURRENT.UF2" "$D/before-$(date +%Y%m%d-%H%M%S).uf2" && say "kept what the keyboard ran: $(ls -t $D/before-*.uf2 | head -1)"
say "copying the new firmware"
cp "$NEW" "$M/" 2>>"$LOG"; sync 2>/dev/null
n=0; while [ -e "$DEV" ] && [ $n -lt 20 ]; do sleep 1; n=$((n+1)); done
if [ -e "$DEV" ]; then say "FAILED: the drive is still there after the copy"; exit 1; fi
n=0; while ! ls /dev/input/by-id/ 2>/dev/null | grep -q "ZMK_Project_bb9900.*event-kbd" && [ $n -lt 20 ]; do sleep 1; n=$((n+1)); done
ls /dev/input/by-id/ | grep -q "ZMK_Project_bb9900.*event-kbd" && say "DONE: the keyboard is back on the new firmware. This window can be closed." || say "FAILED: the keyboard did not come back"
