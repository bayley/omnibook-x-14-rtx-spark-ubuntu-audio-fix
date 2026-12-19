#!/bin/bash
# Speaker tuning for HP OmniBook X 14-ks0xxx (8F22), taken from HP SoftPaq sp175087.
# Run install.sh and extract-tuning.sh first. Adds files only. Undo with uninstall-tuning.sh.
set -euo pipefail
KV=$(cat "$(dirname "$0")/files/built-for" 2>/dev/null || true)
[ -n "$KV" ] || { echo "Run ./build.sh first."; exit 1; }
R=${ROOT_PREFIX:-}                       # only for testing
ACPI=${ACPI_DIR:-/sys/firmware/acpi/tables}
EFI=${EFI_DIR:-/sys/firmware/efi/efivars}
HERE=$(cd "$(dirname "$0")" && pwd)
[ -n "$R" ] || [ "$(id -u)" = 0 ] || { echo "Run with sudo."; exit 1; }
[ "$(cat /sys/class/dmi/id/board_name)" = 8F22 ] || { echo "Not an HP 8F22 board; stopping."; exit 1; }
[ "$(uname -r)" = "$KV" ] || { echo "Built for kernel $KV, but $(uname -r) is running."; exit 1; }
[ -d "$HERE/files/tuning" ] || { echo "Run ./extract-tuning.sh <sp175087.exe> first."; exit 1; }
(cd "$HERE/files/tuning" && sha256sum --quiet -c ../tuning.sha256)
# Which ID will the amp driver use? Prefer the one in the laptop's ACPI tables.
info=$(python3 -I - "$ACPI" <<'PY'
import glob,re,sys
d=b''.join(open(f,'rb').read() for f in sorted(glob.glob(sys.argv[1]+'/DSDT')+glob.glob(sys.argv[1]+'/SSDT*')))
if not d: sys.exit('cannot read ACPI tables')
n=d.count(b'cirrus,firmware-uid\0')
v={x.decode().lower() for x in re.findall(rb'cirrus,firmware-uid\0\x0d([ -~]+)\0',d)}
spk=any(s in d for s in(b'spk-id-gpios',b'01fa-spk-id'))
if n and len(v)!=1: sys.exit('unexpected firmware-uid layout: %d entries, values %s'%(n,sorted(v)))
print(v.pop() if v else 'none','spk' if spk else 'nospk')
PY
) || { echo "Stopping: could not determine the amp ID."; exit 1; }
read -r uid spk <<< "$info"
echo "ACPI amp ID: $uid, speaker-ID pins: $spk"
[ "$spk" = nospk ] || { echo "This laptop distinguishes speaker variants; stopping rather than guessing."; exit 1; }
case $uid in
  none) id=103c8f22
        install -D -m644 "$HERE/files/mt8901-acp-sdw-legacy-mach.ko" "$R/lib/modules/$KV/updates/mt8901-acp-sdw-legacy-mach.ko"
        depmod ${R:+-b "$R"} "$KV"
        case $(modinfo ${R:+-b "$R"} -k "$KV" -n mt8901-acp-sdw-legacy-mach) in */updates/*) ;; *) echo "ERROR: stock card driver would still load"; exit 1;; esac;;
  *8f22*) [[ $uid =~ ^[a-z0-9-]+$ ]] || { echo "Unexpected ID; stopping."; exit 1; }; id=$uid;;
  *) echo "ID does not match board 8F22; stopping."; exit 1;;
esac
# HP stores a speaker ID in EFI. When present, the driver appends -spkidN to the
# name. HP ships a single tuning set for 8F22, so every ID uses the same files.
spkvar=$EFI/HPSpeakerID-c49593a4-d099-419b-a2c3-67e980e61d1e
if [ -e "$spkvar" ]; then
  case $(od -An -tx1 -j4 "$spkvar" | tr -d ' \n') in
    30) id=$id-spkid0;;
    31) id=$id-spkid1;;
    *) echo "Unexpected HPSpeakerID value; stopping."; exit 1;;
  esac
fi
F=$R/lib/firmware/updates/cirrus; B=cs35l56-b0-dsp1-misc-$id
install -d -m755 "$F"
rm -f "$F"/cs35l56-b0-dsp1-misc-*8f22*{.wmfw,-l0u0.bin,-l0u1.bin}   # older names from this script
install -m644 "$HERE/files/tuning/b0_dflt_35l56_3.13.5.wmfw"  "$F/$B.wmfw"
install -m644 "$HERE/files/tuning/b0_dflt_8f22_rw_l0u0.bin"   "$F/$B-l0u0.bin"
install -m644 "$HERE/files/tuning/b0_dflt_8f22_lw_l0u1.bin"   "$F/$B-l0u1.bin"
if [ -z "$R" ] && lsinitramfs "/boot/initrd.img-$KV" | grep -Ec 'mt8901-acp-sdw-legacy-mach|snd-soc-cs35l56' >/dev/null; then update-initramfs -u -k "$KV"; fi
echo "Tuning installed as $B. Shut down fully, then start up again at low volume."
