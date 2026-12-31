#!/bin/bash
# Repairs a small pretend WisOs on a pretend portable SSD (a file): wrong password,
# check, go back after an update that removed a kernel's drivers, read the files.
# Runs as root on a throwaway machine only.
set -euo pipefail
[[ "${GITHUB_ACTIONS:-}" == true && $EUID == 0 ]] || { echo "Only for a throwaway machine."; exit 1; }
repo="$(cd "$(dirname "$0")/../../.." && pwd)"
work="$(mktemp -d)"
trap 'echo "stopped at line $LINENO"' ERR
check() { if "${@:2}"; then echo "yes  $1"; else echo "NO   $1"; exit 1; fi; }
no() { ! "$@"; }
install -D "$repo/components/repair/files/usr/lib/wisos/fit-kernels" /usr/lib/wisos/fit-kernels
tool="$repo/components/repair/files/usr/lib/wisos/repair"

truncate -s 128G "$work/ssd.img"
ssd="$(losetup --find --show --partscan "$work/ssd.img")"
printf 'four little words' | tee "$work/key" >"$work/kept"
mkdir -p "$work/stick/live" "$work/root/etc/grub.d"
head -c 40M /dev/urandom >"$work/stick/live/filesystem.squashfs"
echo kernel >"$work/stick/live/vmlinuz-6.12"
echo start >"$work/stick/live/initrd.img-6.12"
python3 -B - "$repo/components/portable/files" "$ssd" "$work" <<'PY'
import json, sys
from importlib.machinery import SourceFileLoader
from importlib.util import module_from_spec, spec_from_loader
from pathlib import Path
files, ssd, work = sys.argv[1:]
loader = SourceFileLoader("portable", f"{files}/usr/lib/wisos/portable")
portable = module_from_spec(spec_from_loader("portable", loader))
loader.exec_module(portable)
portable.PLACE = Path(work)
portable.chosen = lambda path, number, size: {"path": path, "mounts": []}
(Path(work) / "plan.json").write_text(json.dumps({"path": ssd, "plugged": "1", "size": 1}))
portable.erase()
portable.add_repair(f"{work}/root", Path(work) / "stick")
PY
entry="$work/root/etc/grub.d/42_wisos_repair"
"$entry"
check "the repair system is in the start menu" grep -q "$(blkid -s UUID -o value "${ssd}p4")" "$entry"
mkdir "$work/look"
mount "${ssd}p4" "$work/look"
check "its files are complete" cmp "$work/stick/live/filesystem.squashfs" "$work/look/wisos-repair-amd64/filesystem.squashfs"
umount "$work/look"

# A system with two kernels in a part of their own, and a state from before.
volume=/dev/mapper/wisos-amd64
mount "$volume" "$work/look"
cd "$work/look"
btrfs -q subvolume create @
btrfs -q subvolume create @home
mkdir -p @/usr/bin @/usr/sbin @/usr/lib/modules/{1,2}/kernel @/etc @/boot @/dev @/proc @/sys @home/me
ln -s usr/bin @/bin
cp "$(command -v busybox)" @/usr/bin/sh
printf '#!/bin/sh\necho ran >>/boot/update-grub-ran\n' >@/usr/bin/update-grub
chmod +x @/usr/bin/update-grub
echo "UUID=$(blkid -s UUID -o value "${ssd}p2") /boot ext4 defaults 0 2" >@/etc/fstab
echo good >@/etc/state
echo letter >@home/me/letter
snapshots=timeshift-btrfs/snapshots
mkdir -p $snapshots/2026-12-31_01-02-03 $snapshots/empty
rmdir @/usr/lib/modules/2/kernel @/usr/lib/modules/2
btrfs -q subvolume snapshot -r @ $snapshots/2026-12-31_01-02-03/@
echo '{"comments": "WisOs: before a change"}' >$snapshots/2026-12-31_01-02-03/info.json
mkdir -p @/usr/lib/modules/2/kernel
echo broken >@/etc/state
echo "newer letter" >@home/me/letter
cd /
umount "$work/look"
mount "${ssd}p2" "$work/look"
touch "$work"/look/{vmlinuz,initrd.img}-{1,2}
umount "$work/look"
vgchange -an wisos
cryptsetup close wisos

"$tool" list
check "the disk is found, locked" grep -q "{\"path\": \"${ssd}p5\", \"locked\": true" <("$tool" list)
check "a wrong password is refused" no "$tool" open "${ssd}p5" <<<"wrong"
check "and nothing stays open" test ! -e /dev/mapper/wisos-repair
"$tool" open "${ssd}p5" <"$work/kept"
check "no faults" test -z "$("$tool" check)"
check "one state to go back to" grep -qx '\[{"name": "2026-12-31_01-02-03", "why": "WisOs: before a change"}\]' <("$tool" points)
check "an unknown state is refused" no "$tool" back 2020-01-01_00-00-00
check "files can be read" grep -qx "newer letter" "$("$tool" files)/me/letter"
check "and not changed" no touch "$("$tool" files)/me/x"
"$tool" back 2026-12-31_01-02-03
"$tool" close
check "everything is closed again" test ! -e /dev/mapper/wisos-repair
check "nothing stays mounted" no grep -q wisos-repair /proc/mounts

cryptsetup open --key-file "$work/kept" "${ssd}p5" wisos
vgchange -ay wisos
udevadm settle
mount "$volume" "$work/look"
check "the system is the earlier one" grep -qx good "$work/look/@/etc/state"
check "and can be changed" touch "$work/look/@/etc/x"
check "the personal file is the newest" grep -qx "newer letter" "$work/look/@home/me/letter"
check "the state before the repair is kept" grep -qx broken "$work"/look/@before-repair-*/etc/state
umount "$work/look"
mount "${ssd}p2" "$work/look"
ls -R "$work/look"
check "the kernel without drivers is put aside" test ! -e "$work/look/vmlinuz-2" -a -e "$work/look/without-drivers/initrd.img-2"
check "the other one stays" test -e "$work/look/vmlinuz-1"
check "the start menu was made again" test -e "$work/look/update-grub-ran"
umount "$work/look"
vgchange -an wisos
cryptsetup close wisos

echo "PASS"
