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
btrfs subvolume create "$work/system/@home"
mkdir -p "$work/system/@home/ada/"{.config,Documents,"My pictures"}
# shellcheck disable=SC2016  # the file holds the word $HOME itself
printf 'XDG_DOCUMENTS_DIR="$HOME/Documents"\nXDG_PICTURES_DIR="$HOME/My pictures"\nXDG_DESKTOP_DIR="$HOME/"\n' >"$work/system/@home/ada/.config/user-dirs.dirs"
echo letter >"$work/system/@home/ada/Documents/letter"
chown -R 1000:1000 "$work/system/@home/ada"
umount "$work/system"
blkid "${ssd}p1" "${ssd}p2" >"$work/parts-before"
vgchange -an wisos
cryptsetup close wisos
# The same program, as it would run on an ARM64 PC.
cat >"$work/add.py" <<'PY'
import json, platform, sys
from importlib.machinery import SourceFileLoader
from importlib.util import module_from_spec, spec_from_loader
from pathlib import Path
files, ssd, work = sys.argv[1:]
platform.machine = lambda: "aarch64"
loader = SourceFileLoader("portable", f"{files}/usr/lib/wisos/portable")
portable = module_from_spec(spec_from_loader("portable", loader))
loader.exec_module(portable)
portable.PLACE = Path(work) / "place"
portable.PLACE.mkdir(exist_ok=True)
portable.chosen = lambda path, number, size: {"path": path, "mounts": []}
(portable.PLACE / "plan.json").write_text(json.dumps({"path": ssd, "plugged": "1", "size": 1, "add": True}))
(portable.PLACE / "key").write_text("four little words")
parts, locked = portable.add()
assert parts[0]["device"] == "/dev/mapper/wisos-arm64" and parts[1]["device"].endswith("p3") and locked
root = Path(work) / "root"
(root / "home/ada").mkdir(parents=True)
(root / "etc").mkdir()
portable.os.chown(root / "home/ada", 1000, 1000)
portable.share_files(root)
PY
python3 -B "$work/add.py" "$here" "$ssd" "$work"
cat "$work/root/etc/fstab"
check "the first system's start parts are unchanged" cmp "$work/parts-before" <(blkid "${ssd}p1" "${ssd}p2")
check "the second system got its room" test "$(blockdev --getsize64 /dev/mapper/wisos-arm64)" -ge $((39 * 1024 ** 3))
check "its fstab is valid and names both folders" test "$(grep -c 'none bind' "$work/root/etc/fstab")" = 2
mkdir -p /home/.first /home/ada/{Documents,"My pictures"}
grep -v '^#' "$work/root/etc/fstab" >"$work/fstab"
mount --fstab "$work/fstab" -a
check "a letter of the first system is there" grep -qx letter /home/ada/Documents/letter
umount "/home/ada/My pictures" /home/ada/Documents /home/.first
vgchange -an wisos
cryptsetup close wisos
said="$(python3 -B "$work/add.py" "$here" "$ssd" "$work" 2>&1 || true)"
check "adding twice is refused" grep -q "already holds a WisOs" <<<"$said"
btrfs check --readonly /dev/mapper/wisos-amd64
mount /dev/mapper/wisos-amd64 "$work/system"
check "a second system fits later and the files are unharmed" test "$(sha256sum <"$work/system/file")" = "$before"
umount "$work/system"
