#!/bin/bash
# Makes the parts of a portable SSD on a pretend disk (a file), opens them as
# another PC would, and adds a second system later without losing anything.
# Runs as root on a throwaway machine only: it changes LVM's settings.
set -euo pipefail
[[ "${GITHUB_ACTIONS:-}" == true ]] || { echo "Only for a throwaway machine."; exit 1; }
here="$(cd "$(dirname "$0")/../files" && pwd)"
work="$(mktemp -d)"
check() { if "${@:2}"; then echo "yes  $1"; else echo "NO   $1"; exit 1; fi; }

# Another PC's own volumes, which must stay closed.
truncate -s 1G "$work/pc.img"
pc="$(losetup --find --show "$work/pc.img")"
vgcreate -q foreign "$pc"
lvcreate -q --yes -l '100%FREE' -n data foreign
vgchange -an foreign

truncate -s 128G "$work/ssd.img"
ssd="$(losetup --find --show --partscan "$work/ssd.img")"
printf 'four little words' >"$work/key"
cp "$work/key" "$work/kept"
python3 -B - "$here" "$ssd" "$work" <<'PY'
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
parts, locked = portable.erase()
print(json.dumps(parts, indent=1), locked)
assert [p["mountPoint"] for p in parts] == ["/", "/boot", "/boot/efi"] and all(p["uuid"] for p in parts) and locked
portable.close()
PY
check "the password is gone after use" test ! -e "$work/key"
check "the SSD is locked again" test ! -e /dev/mapper/wisos
lsblk -o NAME,SIZE,FSTYPE,LABEL,PARTLABEL "$ssd"

# The setting that the installer writes, taken from the installer's own step.
python3 -B - "$here" >/etc/lvm/lvmlocal.conf <<'PY'
import sys, types
sys.modules["libcalamares"] = types.ModuleType("libcalamares")
text = open(f"{sys.argv[1]}/usr/share/wisos/portable/modules/bootloader-config/main.py", encoding="utf-8").read()
step = {}
exec(text, step)
print(step["FILES"]["etc/lvm/lvmlocal.conf"], end="")
PY
cat /etc/lvm/lvmlocal.conf
# The test machine's own rules may have opened the foreign volume again before
# ours were in place. Close it now: from here on only our rule keeps it closed.
udevadm settle
if [[ -e /dev/mapper/foreign-data ]]; then dmsetup remove foreign-data; fi
udevadm trigger --action=change "/sys/class/block/$(basename "$pc")"
udevadm settle
check "the PC's own volumes are closed at the start" test ! -e /dev/mapper/foreign-data
cryptsetup open --key-file "$work/kept" "${ssd}p5" wisos
vgchange -ay
check "the system's volume opens" test -e /dev/mapper/wisos-amd64
check "the PC's own volumes stay closed" test ! -e /dev/mapper/foreign-data
udevadm settle
for part in 1 2 4; do
    udevadm test --action=add "/sys/class/block/$(basename "$ssd")p$part" 2>/dev/null | grep -E 'PARTLABEL|ENTRY_NAME' || true
done

mkdir "$work/system"
mount /dev/mapper/wisos-amd64 "$work/system"
head -c 300M /dev/urandom >"$work/system/file"
before="$(sha256sum <"$work/system/file")"
btrfs filesystem resize 50G "$work/system"
lvreduce --yes -L 51G wisos/amd64
lvcreate --yes -L 40G -n arm64 wisos
mkfs.btrfs -q /dev/mapper/wisos-arm64
sync
umount "$work/system"
btrfs check --readonly /dev/mapper/wisos-amd64
mount /dev/mapper/wisos-amd64 "$work/system"
check "a second system fits later and the files are unharmed" test "$(sha256sum <"$work/system/file")" = "$before"
umount "$work/system"
