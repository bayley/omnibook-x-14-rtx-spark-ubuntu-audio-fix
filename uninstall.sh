#!/bin/bash
set -euo pipefail
KV=$(cat "$(dirname "$0")/files/built-for" 2>/dev/null || true)
[ -n "$KV" ] || { echo "Run ./build.sh first."; exit 1; }
R=${ROOT_PREFIX:-}
UCM=$R/usr/share/alsa/ucm2
[ -n "$R" ] || [ "$(id -u)" = 0 ] || { echo "Run with sudo."; exit 1; }
rm -f "$R/lib/modules/$KV/updates/soundwire-mtk.ko" \
      "$R/lib/modules/$KV/updates/mt8901-acp-sdw-legacy-mach.ko" \
      "$UCM/MediaTek/mt8901-soundwir/HiFi-cs35l56x2-cs42l43.conf" \
      "$UCM/conf.d/mt8901-soundwir/HP-HPOmniBookXLaptop14_ks0xxx-8F22.conf"
rmdir --ignore-fail-on-non-empty "$R/lib/modules/$KV/updates" 2>/dev/null || true
depmod ${R:+-b "$R"} "$KV"
if [ -z "$R" ] && lsinitramfs "/boot/initrd.img-$KV" | grep -Ec 'soundwire-mtk|mt8901-acp-sdw-legacy-mach' >/dev/null; then update-initramfs -u -k "$KV"; fi
echo "Removed. Reboot to return to the stock driver."
