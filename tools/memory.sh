#!/bin/sh
# Prints the memory of each Qaws process in MB, on an emulator or a device with adb root.
#
#   adb root; sh tools/memory.sh
#
# pss: own memory plus its share of shared memory; dirty: private memory that is freed only when the process ends.
#
# Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net
adb shell 'for p in $(ps -A -o PID,NAME | grep qaws | sed "s/^ *//;s/ .*//"); do echo "P $p $(cat /proc/$p/cmdline | tr "\0" " ")"; cat /proc/$p/smaps_rollup; done' | tr -d '\r' | awk '
function pr() { printf "%-14s pss %6.1f   dirty %6.1f\n", n, p / 1024, d / 1024; T += p; D += d }
/^P / { if (n != "") pr(); n = $3; sub(/.*qaws/, "", n); sub(/_disable_art_image_.*/, "", n); if (n == "") n = "(the app)" }
/^Pss:/ { p = $2 } /^Private_Dirty:/ { d = $2 }
END { pr(); printf "all            pss %6.1f   dirty %6.1f\n", T / 1024, D / 1024 }'
