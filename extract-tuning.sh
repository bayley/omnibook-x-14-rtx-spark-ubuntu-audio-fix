#!/bin/bash
# Copies this board's amp firmware and tuning out of HP's SoftPaq sp175087.exe.
# The .exe is only unpacked, never run. The files belong to HP/Cirrus Logic:
# keep them on your own laptop and do not redistribute them.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
[ $# = 1 ] && [ -f "$1" ] || { echo "Usage: $0 /path/to/sp175087.exe"; exit 1; }
Z=$(command -v 7z || command -v 7zz) || { echo "Install 7-Zip first: sudo apt install 7zip"; exit 1; }
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
X=src/Driver/IHV_1_Cirrus/XU_Ext/hp
"$Z" e -y -o"$T" "$1" "$X/fw/35L56/3.13.5/dflt/b0_dflt_35l56_3.13.5.wmfw" \
  "$X/tn/35L56/8F22/dflt/b0_dflt_8f22_lw_l0u1.bin" "$X/tn/35L56/8F22/dflt/b0_dflt_8f22_rw_l0u0.bin" >/dev/null
(cd "$T" && sha256sum --quiet -c "$HERE/files/tuning.sha256")
mkdir -p "$HERE/files/tuning"; cp "$T"/b0_* "$HERE/files/tuning/"
echo "Tuning extracted and verified. Next: sudo ./install-tuning.sh"
