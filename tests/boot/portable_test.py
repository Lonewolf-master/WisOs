#!/usr/bin/env python3
"""Make a portable SSD on one virtual PC, then use it on two others.

The first other PC has a different board and graphics card, the second checks
Secure Boot signatures. Each has an internal disk that must not change, and each
is new: it has never seen the SSD. No network.
"""
import argparse
import base64
import os
import random
import re
import secrets
import shutil
import subprocess
import sys
import tempfile
import threading
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import boot_test
import install_test

SSD_SIZE = 130 * 10**9  # sparse: only written parts use real space
NOTHING_STARTED = "UEFI Interactive Shell"  # the firmware found no system: stop at once
WARNER = Path(__file__).parents[2] / "components/portable/files/usr/lib/wisos/unplugged"
PASSWORD = "four Little words-7"
MAKE_UNIT = install_test.INSTALL_UNIT.replace("install.sh", f"portable.sh '{PASSWORD}'")
# The self-test, then a file that must still be there on the next PC.
FIRST = r"""exec >/dev/ttyS0 2>&1
SELFTEST
echo SECRET >/home/wisos/letter.txt; chown wisos: /home/wisos/letter.txt
hostnamectl hostname carried
systemctl poweroff
"""
CHECK = r"""sleep 5
root=$(findmnt -nvo SOURCE /); home=$(findmnt -nvo SOURCE /home)
echo "WISOS-INFO root $root home $home, $(systemd-detect-virt), $(cat /sys/class/dmi/id/product_name), $(cut -d' ' -f1-3 /proc/version)"
say() { if "${@:2}"; then echo "WISOS-PORTABLE $1 pass"; else echo "WISOS-PORTABLE $1 fail"; fi; }
say encrypted test "$root $home" = "/dev/mapper/wisos-$(dpkg --print-architecture) /dev/mapper/wisos-$(dpkg --print-architecture)"
say luks2 sh -c "cryptsetup status wisos | tee /dev/stderr | grep -q 'type: *LUKS2'"
say internal-disk-unused sh -c "! grep -q vda /proc/mounts /proc/swaps"
say start-parts-hidden sh -c "test \$(for p in WisOs-start WisOs-kernel-$(dpkg --print-architecture) WisOs; do udevadm info /dev/disk/by-partlabel/\$p; done | grep -c UDISKS_IGNORE=1) = 3"
say volume-rule-at-start sh -c "lsinitramfs /boot/initrd.img-\$(uname -r) | grep -q etc/lvm/lvmlocal.conf"
say our-start-screen test "$(plymouth-set-default-theme)" = wisos
say undo-works sh -c "/usr/lib/wisos/snapshot test && timeshift --list --btrfs --scripted | tee /dev/stderr | grep -q 'WisOs: test'"
say no-new-system sh -c "! cat /sys/firmware/efi/efivars/Boot0* | tr -d '\0' | grep -aiE 'debian|shim'"
say menu-knows-only-itself sh -c "! grep -q 'os-prober' /boot/grub/grub.cfg || ! grep -A3 'BEGIN /etc/grub.d/30_os-prober' /boot/grub/grub.cfg | grep -q menuentry"
"""
SECOND = CHECK + r"""say file-kept grep -qx SECRET /home/wisos/letter.txt
say setting-kept test "$(cat /etc/hostname)" = carried
say secure-boot sh -c "od -An -tu1 -j4 /sys/firmware/efi/efivars/SecureBoot-* | grep -qw 1"
# For the next start: something to repair, and the repair system instead of WisOs.
touch /etc/wisos-broken
echo 'set default=wisos-repair' >/boot/grub/custom.cfg
echo WISOS-SECOND done
sync; systemctl poweroff
"""


REPAIR = r"""echo "WISOS-INFO started"
say() { if "${@:2}"; then echo "WISOS-PORTABLE $1 pass"; else echo "WISOS-PORTABLE $1 fail"; fi; }
tool=/usr/lib/wisos/repair
say repair-system test -e /run/live/medium/wisos-repair-amd64/filesystem.squashfs
$tool list
disk=$($tool list | python3 -c 'import json, sys; print([one["path"] for one in json.load(sys.stdin) if one["locked"]][0])')
say repair-wrong-password sh -c "! echo wrong | $tool open $disk"
say repair-open sh -c "printf '%s' 'THE-PASSWORD' | $tool open $disk"
say repair-finds-no-faults test -z "$($tool check | tee /dev/stderr)"
say repair-files grep -qx SECRET "$($tool files)/wisos/letter.txt"
$tool points
name=$($tool points | python3 -c 'import json, sys; print(json.load(sys.stdin)[0]["name"])')
say repair-back $tool back "$name"
$tool close
say repair-closed test ! -e /dev/mapper/wisos-repair
mkdir -p /run/kernels; mount /dev/disk/by-partlabel/WisOs-kernel-amd64 /run/kernels; rm /run/kernels/grub/custom.cfg; umount /run/kernels
echo WISOS-REPAIRED done
sync; systemctl poweroff
"""
AFTER = r"""say() { if "${@:2}"; then echo "WISOS-PORTABLE $1 pass"; else echo "WISOS-PORTABLE $1 fail"; fi; }
say change-undone test ! -e /etc/wisos-broken
say file-kept-after-repair grep -qx SECRET /home/wisos/letter.txt
say desktop systemctl is-active display-manager.service
echo WISOS-AFTER done
sync; systemctl poweroff
"""


def unit(script):
    encoded = base64.b64encode(script.encode()).decode()
    return (f"[Unit]\nDescription=WisOs portable test\nAfter=display-manager.service\n[Service]\nStandardOutput=file:/dev/ttyS0\n"
            f"StandardError=inherit\nExecStart=/bin/bash -c 'echo {encoded} | base64 -d >/run/portable-check; bash /run/portable-check'\n")


def ssd_options(ssd, start=True):
    """start=False while the SSD is made: then the PC must start from the stick."""
    return ["-drive", f"if=none,id=ssd,format=raw,file={ssd}",
            "-device", "usb-storage,id=plug,drive=ssd,serial=WISOSSSD" + (",bootindex=1" if start else "")]


def type_keys(sock, text):
    """Types on the virtual keyboard. A new line is the Enter key."""
    special = {" ": ["spc"], "-": ["minus"]}
    for sign in text:
        keys = ["ret"] if sign == "\n" else special.get(sign) or (["shift", sign.lower()] if sign.isupper() else [sign])
        boot_test.talk(sock, {"execute": "send-key", "arguments": {"keys": [{"type": "qcode", "data": k} for k in keys]}})
        time.sleep(0.05)


def unlock(sock, log, out, name, stop, arm64):
    """Types the password, first a wrong one. Nothing on the screen can be read
    by a program here, so it is typed again until the system starts."""
    # Too early, and the keys would land in the starter's menu.
    waits = (240, 90, 600, 600) if arm64 else (45, 15, 40, 40)
    for wait, word in zip(waits, ("this is not the password", PASSWORD, PASSWORD, PASSWORD)):
        if stop.wait(wait) or "WISOS-" in log.read_text(errors="replace"):
            return
        try:
            boot_test.screenshot(sock, out / f"password-{name}.png")
            type_keys(sock, word)
            boot_test.screenshot(sock, out / f"password-{name}-typed.png")
            type_keys(sock, "\n")
        except (OSError, ValueError) as error:
            print(f"Typing failed: {error}")


def start(work, out, name, ssd, host, script, pattern, extra=(), arm64=False, minutes=15, network=False, **ending):
    """Uses the SSD on a PC that never saw it. Without a script the start belongs to WisOs alone."""
    log = out / f"{name}.log"
    log.write_text("")
    cmd = boot_test.command(None, "uefi", work, host, log, 4096, [*ssd_options(ssd), *(install_test.start_unit(unit(script)) if script else [])], arm64=arm64)
    if network:
        cmd[cmd.index("-nic") + 1] = "user,model=virtio-net-pci"
    if name == "secure" and arm64:
        shutil.copy(boot_test.AAVMF / "AAVMF_VARS.ms.fd", work / "vars.fd")
        cmd = [word.replace("AAVMF_CODE.fd", "AAVMF_CODE.ms.fd") for word in cmd]
    elif name == "secure":
        # Microsoft's keys are in this firmware, as in PCs from the shop.
        shutil.copy(boot_test.OVMF / "OVMF_VARS_4M.ms.fd", work / "vars.fd")
        cmd = [word.replace("OVMF_CODE_4M.fd", "OVMF_CODE_4M.ms.fd") for word in cmd]
        cmd[cmd.index("q35")] = "q35,smm=on"
    cmd += extra
    stop = threading.Event()
    typing = threading.Thread(target=unlock, args=(work / "qmp", log, out, name, stop, arm64))
    typing.start()
    try:
        install_test.watch(cmd, log, rf"{pattern}|{NOTHING_STARTED}", 60 * minutes * (8 if arm64 else 1), work, out / f"{name}.png", firmware="uefi", **ending)
    finally:
        stop.set()
        typing.join()
    text = log.read_text(errors="replace")
    print(text)
    return text


def pull_out(picture, problems, log, moment):
    """Unplugs the SSD, takes a picture of what the user sees, and waits for the PC to turn itself off.
    moment gets what the log said just before."""
    def pull(sock):
        moment.append(log.read_text(errors="replace"))
        boot_test.talk(sock, {"execute": "device_del", "arguments": {"id": "plug"}})
        time.sleep(12)
        boot_test.screenshot(sock, picture)
        ends = time.monotonic() + 60
        while time.monotonic() < ends:
            time.sleep(2)
            try:
                boot_test.talk(sock)
            except (OSError, ValueError):
                return
        problems.append("the PC stayed on without its SSD")
    return pull


def unplug(work, out, ssd, host):
    """Pulls the SSD out while it is busy, twice, and once in quiet work, and looks at it after each time."""
    script = base64.b64encode((install_test.GUEST / "power.py").read_bytes()).decode()
    warner = base64.b64encode(WARNER.read_bytes()).decode()
    # A finished ISO may not have the warning yet.
    script = (f"systemctl is-active wisos-unplugged || {{ echo {warner} | base64 -d >/run/warner; systemd-run python3 /run/warner; }}\n"
              f"sleep 10; echo {script} | base64 -d >/run/power.py; exec python3 /run/power.py /")
    before, problems = "", []
    for turn in range(4):
        quiet, last, moment = turn == 2, turn == 3, []
        log = out / f"unplug-{turn}.log"
        ending = {"settle": 2} if last else {"settle": random.uniform(2, 12), "ending": pull_out(out / f"unplugged-{turn}.png", problems, log, moment)}
        now = start(work, out, f"unplug-{turn}", ssd, host, script + " typing" * quiet,
                    r"^WISOS-POWER" if last else r"^WISOS-(SAVED \d+|TYPED 2\d)", cut=True, **ending)
        problems += [f"unplugged {turn} times: {problem}" for problem in install_test.after_cut(before, now)]
        if problems:
            return problems
        # The typing goes on for a while without the SSD. That does not count.
        before = moment[0] if quiet and moment else now
    return []


def contains(path, words):
    """Which of the words are in the used parts of a sparse file."""
    found, longest = set(), max(map(len, words))
    with path.open("rb") as file:
        place, end = 0, path.stat().st_size
        while place < end:
            try:
                begin = os.lseek(file.fileno(), place, os.SEEK_DATA)
            except OSError:  # nothing more is written
                break
            place = os.lseek(file.fileno(), begin, os.SEEK_HOLE)
            file.seek(begin)
            left, tail = place - begin, b""
            while left > 0:
                block = file.read(min(left, 1 << 24))
                left -= len(block)
                found |= {word for word in words if word in tail + block}
                tail = block[-longest:]
    return found


def make(iso, out, work, ssd, host, files=None, add=()):
    """Installs WisOs on the SSD, from the ISO, as a user would. add=("add",)
    puts a second system beside the one that is there. True when it worked."""
    arm64 = boot_test.is_arm64(iso)
    payload, guest = work / "test.iso", work / "guest"
    shutil.copytree(install_test.GUEST, guest)
    if files:
        shutil.copytree(files, guest / "files", symlinks=True)
    subprocess.run(["xorriso", "-as", "mkisofs", "-quiet", "-R", "-V", "WISOSTEST", "-o", str(payload), str(guest)], check=True)
    logs = {name: out / f"make-{name}.log" for name in ("live", "install")}
    for log in logs.values():
        log.write_text("")
    unit = MAKE_UNIT.replace(f"'{PASSWORD}'", " ".join([f"'{PASSWORD}'", *add]))
    cmd = boot_test.command(Path(iso).resolve(), "uefi", work, host, logs["live"], 4096, [
        *(["-chardev", f"file,id=making,path={logs['install']}", "-device", "pci-serial,chardev=making"] if arm64
          else ["-serial", f"file:{logs['install']}"]), "-drive", f"file={payload},media=cdrom,readonly=on",
        *ssd_options(ssd, start=False), *install_test.start_unit(unit)])
    done = install_test.watch(cmd, logs["install"], rf"^WISOS-INSTALL (pass|fail)|{NOTHING_STARTED}", 1500 * (8 if arm64 else 1), work, out / "make.png",
                              firmware="uefi", asking=logs["live"])
    print(logs["install"].read_text(errors="replace"))
    return done is not None and done.group(1) == "pass"


def run(iso, out, files=None, only_unplug=False):
    out = Path(out).resolve()
    out.mkdir(parents=True, exist_ok=True)
    problems, secret, arm64 = [], secrets.token_hex(16), boot_test.is_arm64(iso)
    with tempfile.TemporaryDirectory(prefix="wisos-portable-", dir=out) as tmp:
        work = Path(tmp)
        ssd, host = work / "ssd.img", work / "host.img"
        with ssd.open("wb") as file:
            file.truncate(SSD_SIZE)
        before = boot_test.make_host_disk(host)
        made = make(iso, out, work, ssd, host, files)
        if boot_test.digest(host) != before:
            problems.append("making the SSD changed the internal disk")
        if not made:
            return problems + ["the SSD was not made"]
        if only_unplug:
            return problems + unplug(work, out, ssd, host)

        text = start(work, out, "other", ssd, host, (CHECK + FIRST).replace("SELFTEST", "/usr/lib/wisos/selftest").replace("SECRET", secret),
                     r"reboot: Power down|^WISOS-NEVER", ["-cpu", "cortex-a76"] if arm64 else ["-machine", "pc", "-vga", "virtio"], arm64)
        problems += [f"on another PC: {problem}" for problem in boot_test.verdict(text)]
        problems += portable_problems(text, "on another PC", 9)
        text = start(work, out, "secure", ssd, host, SECOND.replace("SECRET", secret), r"^WISOS-SECOND done", arm64=arm64)
        problems += portable_problems(text, "with Secure Boot", 12)
        if not arm64:  # too slow there
            text = start(work, out, "repair", ssd, host, REPAIR.replace("SECRET", secret).replace("THE-PASSWORD", PASSWORD), r"^WISOS-REPAIRED done")
            problems += portable_problems(text, "in the repair system", 7)
            text = start(work, out, "after-repair", ssd, host, AFTER.replace("SECRET", secret), r"^WISOS-AFTER done")
            problems += portable_problems(text, "after the repair", 3)
        if boot_test.digest(host) != before:
            problems.append("using the SSD changed the internal disk")
        # GRUB lies outside the encrypted part. Finding it proves that this search works.
        found = contains(ssd, [secret.encode(), b"GRUB", b"/etc/passwd-", b"WISOS-CHECK"])
        if b"GRUB" not in found:
            problems.append("the search for readable files does not work")
        problems += [f"readable without the password: {word.decode()}" for word in found - {b"GRUB"}]
        if not arm64:  # hours there, and nothing in it depends on the processor
            problems += unplug(work, out, ssd, host)
    return problems


def portable_problems(text, where, expected):
    checks = dict(re.findall(r"^WISOS-PORTABLE (\S+) (pass|fail)\s*$", text, re.M))
    problems = [f"{where}: {name}" for name, result in checks.items() if result == "fail"]
    if len(checks) != expected:
        problems.append(f"{where}: {len(checks)} of {expected} checks reported")
    return problems


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("iso", type=Path)
    parser.add_argument("--out", type=Path, default=Path("boot-results"))
    parser.add_argument("--refresh", action="store_true", help="use this folder's own files instead of the ISO's while making the SSD")
    parser.add_argument("--only-unplug", action="store_true", help="make the SSD, then only pull it out while it is busy")
    args = parser.parse_args()
    if not args.iso.is_file():
        parser.error(f"{args.iso} does not exist")
    problems = run(args.iso, args.out, boot_test.tree.files() if args.refresh else None, args.only_unplug)
    print("FAIL: " + "; ".join(problems) if problems else "PASS")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
