#!/bin/bash
# Builds the two patched audio drivers for the running kernel (no root needed).
set -euo pipefail
cd "$(dirname "$0")"
WANT=7.0.0-2027-nvidia-bos
KV=$(uname -r); KH=/lib/modules/$KV/build
if [ "$KV" != "$WANT" ] && [ "${FORCE:-}" != 1 ]; then
  echo "src/ is from kernel $WANT, but $KV is running."
  echo "Check first whether your kernel already has these fixes. Otherwise apply patches/"
  echo "to that kernel's own source, or set FORCE=1 to try src/ as it is."; exit 1
fi
[ -d "$KH" ] || { echo "Kernel headers for $KV are missing."; exit 1; }
B=$(mktemp -d); trap 'rm -rf "$B"' EXIT
cp -r src/soundwire src/mach "$B/"
make -C "$KH" M="$B/soundwire/mediatek" CONFIG_SOUNDWIRE_MTK=m CONFIG_SOUNDWIRE_MTK_MT8901_CLK=y modules
make -C "$KH" M="$B/mach" modules
strip --strip-debug -o files/soundwire-mtk.ko "$B/soundwire/mediatek/soundwire-mtk.ko"
strip --strip-debug -o files/mt8901-acp-sdw-legacy-mach.ko "$B/mach/mt8901-acp-sdw-legacy-mach.ko"
echo "$KV" > files/built-for
echo "Built for $KV. Next: sudo ./install.sh"
