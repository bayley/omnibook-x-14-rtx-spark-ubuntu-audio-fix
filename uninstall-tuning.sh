#!/bin/bash
set -euo pipefail
KV=$(cat "$(dirname "$0")/files/built-for" 2>/dev/null || true)
[ -n "$KV" ] || { echo "Run ./build.sh first."; exit 1; }
R=${ROOT_PREFIX:-}
[ -n "$R" ] || [ "$(id -u)" = 0 ] || { echo "Run with sudo."; exit 1; }
rm -f "$R"/lib/firmware/updates/cirrus/cs35l56-b0-dsp1-misc-*8f22*{.wmfw,-l0u0.bin,-l0u1.bin} "$R/lib/modules/$KV/updates/mt8901-acp-sdw-legacy-mach.ko"
rmdir --ignore-fail-on-non-empty "$R/lib/firmware/updates/cirrus" "$R/lib/firmware/updates" "$R/lib/modules/$KV/updates" 2>/dev/null || true
depmod ${R:+-b "$R"} "$KV"
if [ -z "$R" ] && lsinitramfs "/boot/initrd.img-$KV" | grep -c mt8901-acp-sdw-legacy-mach >/dev/null; then update-initramfs -u -k "$KV"; fi
echo "Tuning removed. Shut down fully and start up again to return to the low-volume mode."
