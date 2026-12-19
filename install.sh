#!/bin/bash
# Internal audio fix for HP OmniBook X 14-ks0xxx (board 8F22).
# Adds files only; no packaged file is modified. Undo with uninstall.sh.
set -euo pipefail
KV=$(cat "$(dirname "$0")/files/built-for" 2>/dev/null || true)
[ -n "$KV" ] || { echo "Run ./build.sh first."; exit 1; }
R=${ROOT_PREFIX:-}                       # only for testing
HERE=$(cd "$(dirname "$0")" && pwd)
UCM=$R/usr/share/alsa/ucm2
[ -n "$R" ] || [ "$(id -u)" = 0 ] || { echo "Run with sudo."; exit 1; }
[ "$(uname -r)" = "$KV" ] || { echo "Built for kernel $KV, but $(uname -r) is running. Rebuild first."; exit 1; }
[ "$(cat /sys/class/dmi/id/board_name)" = 8F22 ] || { echo "Not an HP 8F22 board; stopping."; exit 1; }
[ -d "$UCM/MediaTek/mt8901-soundwir" ] || { echo "alsa-ucm-conf RTX Spark profiles are missing; stopping."; exit 1; }
for m in soundwire-mtk mt8901-acp-sdw-legacy-mach; do
  install -D -m644 "$HERE/files/$m.ko" "$R/lib/modules/$KV/updates/$m.ko"
done
install -m644 "$HERE/files/HiFi-cs35l56x2-cs42l43.conf" "$UCM/MediaTek/mt8901-soundwir/"
install -m644 "$HERE/files/HP-HPOmniBookXLaptop14_ks0xxx-8F22.conf" "$UCM/conf.d/mt8901-soundwir/"
depmod ${R:+-b "$R"} "$KV"
for m in soundwire-mtk mt8901-acp-sdw-legacy-mach; do
  got=$(modinfo ${R:+-b "$R"} -k "$KV" -n $m)
  case $got in */updates/$m.ko) ;; *) echo "ERROR: $got would still be loaded"; exit 1;; esac
done
if [ -z "$R" ] && lsinitramfs "/boot/initrd.img-$KV" | grep -Ec 'soundwire-mtk|mt8901-acp-sdw-legacy-mach' >/dev/null; then update-initramfs -u -k "$KV"; fi
echo "Installed. Reboot to activate."
