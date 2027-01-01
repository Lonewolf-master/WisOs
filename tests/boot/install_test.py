#!/usr/bin/env python3
"""Install WisOs on an empty virtual disk with no network, then start it from there.

The test's instructions reach the VM through QEMU and a small second disc, so
the image itself contains no way to start an unattended, disk-erasing install.
"""
import argparse
import base64
import random
import re
import subprocess
import sys
import tempfile
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import boot_test

GUEST = Path(__file__).parent / "guest"
DISK_SIZE = 40 * 1024**3  # sparse: only written parts use real space
INSTALL_UNIT = """[Unit]
Description=WisOs install test
After=display-manager.service
[Service]
Type=oneshot
ExecStart=/bin/mkdir -p /run/wisos-test
ExecStart=/bin/mount -o ro /dev/disk/by-label/WISOSTEST /run/wisos-test
ExecStart=/bin/bash /run/wisos-test/install.sh
"""
CHECK_UNIT = """[Unit]
Description=WisOs self-test on the installed system
After=display-manager.service
[Service]
ExecStart=/usr/lib/wisos/selftest
"""
# Changes the system after a snapshot and undoes that. The next start must not
# have the change, and must still have the personal file.
UNDO_UNIT = """[Unit]
Description=WisOs undo test
After=multi-user.target
[Service]
Type=oneshot
StandardOutput=file:/dev/ttyS0
StandardError=inherit
ExecStart=/bin/bash -c 'findmnt -no SOURCE,FSROOT /; /usr/lib/wisos/snapshot "undo test" || cat /run/wisos-snapshot.log; \
  runuser -u wisos -- sh -c "echo first >/home/wisos/letter.txt"; systemctl start wisos-earlier-versions-now.service; \
  runuser -u wisos -- sh -c "echo second >/home/wisos/letter.txt"; \
  echo EARLIER_HERE | base64 -d | bash; \
  touch /etc/wisos-changed /home/wisos/personal; device=$$(findmnt -nvo SOURCE /); \
  timeshift --list --btrfs --scripted --snapshot-device $$device; \
  name=$$(timeshift --list --btrfs --scripted --snapshot-device $$device | grep "undo test" | grep -oE "[0-9]{4}(-[0-9]{2}){2}_[0-9]{2}(-[0-9]{2}){2}" | tail -1); \
  echo "WISOS-INFO going back to $$name"; \
  timeshift --restore --btrfs --scripted --yes --skip-grub --snapshot-device $$device --snapshot "$$name"; sync; echo WISOS-UNDONE'
"""
AFTER_UNIT = """[Unit]
Description=WisOs check after undo
After=display-manager.service
[Service]
Type=oneshot
StandardOutput=file:/dev/ttyS0
ExecStart=/bin/bash -c 'sleep 5; if [[ ! -e /etc/wisos-changed && -e /home/wisos/personal ]] && systemctl is-active display-manager.service; then echo WISOS-UNDO pass; else ls -l /etc/wisos-changed /home/wisos; echo WISOS-UNDO fail; fi'
"""
# The power goes while WisOs is busy writing. Killing the virtual PC loses all that
# Linux had not sent to the disk yet. What a real disk's own memory loses is not covered.
POWER_UNIT = """[Unit]
Description=WisOs power-loss test
After=display-manager.service multi-user.target
[Service]
StandardOutput=file:/dev/ttyS0
ExecStart=/bin/sh -c 'sleep 10; echo POWER_HERE | base64 -d >/run/power.py; exec python3 /run/power.py'
"""
CUTS = 3
MOST_LOST = 10  # seconds of work, on a portable SSD
# The home folder: an earlier version comes back, the user cannot delete the
# pictures, and large changing folders are left out. Runs before the undo.
EARLIER = """set -u
as() { runuser -u wisos -- "$@"; }
cd /; snapper --no-dbus -c home list; systemctl is-enabled snapper-timeline.timer snapper-cleanup.timer
as /usr/lib/wisos/earlier list /home/wisos/letter.txt
number=$(as /usr/lib/wisos/earlier list /home/wisos/letter.txt | head -1 | cut -f1)
as /usr/lib/wisos/earlier back /home/wisos/letter.txt "$number"
as rm -rf "/home/.snapshots/$number/snapshot/wisos" 2>/dev/null
if [ "$(cat /home/wisos/letter.txt)" = first ] && [ -e "/home/.snapshots/$number/snapshot/wisos/letter.txt" ] &&
    grep -rqx second /home/wisos/.local/share/Trash/files && [ "$(stat -c %i /home/wisos/.cache)" = 256 ]; then
    echo WISOS-EARLIER pass
else
    ls -la /home/wisos /home/.snapshots; echo WISOS-EARLIER fail
fi
"""


def start_unit(text):
    """QEMU options that make systemd in the VM run one extra unit."""
    options = []
    for name, value in (("systemd.extra-unit.wisos-test.service", text),
                        ("systemd.unit-dropin.graphical.target", "[Unit]\nWants=wisos-test.service\n")):
        encoded = base64.b64encode(value.encode()).decode()
        options += ["-smbios", f"type=11,value=io.systemd.credential.binary:{name}={encoded}"]
    return options


def watch(cmd, log, pattern, timeout, work, picture, settle=8, firmware="bios", asking=None, cut=False, ending=None):
    """Run a VM until the log matches. Return the match, or None.

    asking is the log with requests for pictures and clicks, if it is another one.
    cut: end it like a power cut. ending: something to do before the last picture.
    """
    vm = subprocess.Popen(cmd)
    started = time.monotonic()
    found, answered = None, 0
    console = Path(f"{asking or log}.console")  # only a virtual ARM64 PC has it
    try:
        while found is None and vm.poll() is None and time.monotonic() - started < timeout:
            time.sleep(2)
            text = log.read_text(errors="replace")
            answered = boot_test.fulfil((asking or log).read_text(errors="replace"), answered, work / "qmp", picture.parent, firmware)
            found = re.search(pattern, text, re.M)
            if found is None and console.exists() and "UEFI Interactive Shell" in console.read_text(errors="replace"):
                print("The PC found nothing to start.")
                break
            if found is None and console.exists() and "Please unlock disk" in console.read_text(errors="replace"):
                print("The disk password is asked on the serial port, not on the screen.")
                break
        print(f"Waited {time.monotonic() - started:.0f} s")
        if vm.poll() is None:
            time.sleep(settle)
            try:
                if ending:
                    ending(work / "qmp")
                boot_test.screenshot(work / "qmp", picture)
            except (OSError, ValueError) as error:
                print(f"Screenshot failed: {error}")
    finally:
        if vm.poll() is None:
            if cut:
                vm.kill()
            else:
                vm.terminate()
            try:
                vm.wait(15)
            except subprocess.TimeoutExpired:
                vm.kill()
                vm.wait()
    return found


def after_cut(before, now):
    """What is wrong after a power cut, from the logs before and after it."""
    result = re.search(r"^WISOS-POWER (pass|fail)(.*)", now, re.M)
    kept = re.search(r"^WISOS-KEPT (\d+) (\d+)", now, re.M)
    if not result or not kept:
        return ["did not start again"]
    problems = [result.group(2).strip()] if result.group(1) == "fail" else []
    saved = max((int(n) for n in re.findall(r"^WISOS-SAVED (\d+)\r?$", before, re.M)), default=0)
    typed = [int(n) for n in re.findall(r"^WISOS-TYPED (\d+)\r?$", before, re.M)]
    if typed:
        left = re.search(r"^WISOS-TYPED-KEPT (\d+)", now, re.M)
        lost = typed[-1] - (int(left.group(1)) if left else 0)
        print(f"Unsaved work lost: the last {lost} seconds")
        if lost > MOST_LOST:
            problems.append(f"{lost} seconds of work were lost")
    elif before and not saved:
        problems.append("nothing was saved before the cut, so it proves nothing")
    last, count = int(kept.group(1)), int(kept.group(2))
    if last < saved or count != last:
        problems.append(f"saved files are gone: {saved} were saved, {count} are left")
    return problems


def power(start, out, firmware, work):
    """Cuts the power several times and looks at the system after each cut."""
    unit = POWER_UNIT.replace("POWER_HERE", base64.b64encode((GUEST / "power.py").read_bytes()).decode())
    found, before = [], ""
    for turn in range(CUTS + 1):
        log = out / f"power-{turn}-{firmware}.log"
        log.write_text("")
        last = turn == CUTS
        watch(start(log, start_unit(unit)), log, r"^WISOS-POWER" if last else r"^WISOS-SAVED \d+", 420, work,
              out / f"power-{turn}-{firmware}.png", settle=2 if last else random.uniform(2, 12), firmware=firmware, cut=True)
        now = log.read_text(errors="replace")
        print("\n".join(line for line in now.splitlines() if re.match("WISOS-(KEPT|POWER|INFO)", line)))
        found += [f"power cut {turn}: {problem}" for problem in after_cut(before, now)]
        before = now
        if found:
            break
    return found


def install(iso, firmware, out, work, disk, logs, memory=4096):
    """Installs the ISO on the disk. Returns what went wrong, or nothing."""
    payload = work / "test.iso"
    subprocess.run(["xorriso", "-as", "mkisofs", "-quiet", "-R", "-V", "WISOSTEST",
                    "-o", str(payload), str(GUEST)], check=True)
    extra = ["-serial", f"file:{logs['install']}", "-drive", f"file={payload},media=cdrom,readonly=on",
             *start_unit(INSTALL_UNIT)]
    cmd = boot_test.command(Path(iso).resolve(), firmware, work, disk, logs["live"], memory, extra)
    done = watch(cmd, logs["install"], r"^WISOS-INSTALL (pass|fail)", 1200, work,
                 out / f"install-{firmware}.png", firmware=firmware, asking=logs["live"])
    print(logs["install"].read_text(errors="replace"))
    if done is None:
        return "the installer never finished"
    return "" if done.group(1) == "pass" else "the installer failed"


def run(iso, firmware, out, memory=4096, only_power=False):
    out = Path(out).resolve()
    out.mkdir(parents=True, exist_ok=True)
    logs = {n: out / f"{n}-{firmware}.log" for n in ("live", "install", "installed", "undo", "after-undo")}
    for log in logs.values():
        log.write_text("")
    with tempfile.TemporaryDirectory(prefix="wisos-install-", dir=out) as tmp:
        work = Path(tmp)
        disk = work / "target.img"
        with disk.open("wb") as f:
            f.truncate(DISK_SIZE)
        problem = install(iso, firmware, out, work, disk, logs, memory)
        if problem:
            return [problem]

        def start(log, options):
            return boot_test.command(None, firmware, work, disk, log, memory, options)

        if only_power:
            return power(start, out, firmware, work)
        cmd = boot_test.command(None, firmware, work, disk, logs["installed"], memory, start_unit(CHECK_UNIT))
        watch(cmd, logs["installed"], r"^WISOS-RESULT (pass|fail)", 900, work,
              out / f"installed-{firmware}.png", firmware=firmware)
        text = logs["installed"].read_text(errors="replace")
        print(text)
        found = [f"installed system: {problem}" for problem in boot_test.verdict(text)]

        undo = UNDO_UNIT.replace("EARLIER_HERE", base64.b64encode(EARLIER.encode()).decode())
        for name, unit, sign in (("undo", undo, r"^WISOS-UNDONE|reboot: "), ("after-undo", AFTER_UNIT, r"^WISOS-UNDO (pass|fail)")):
            cmd = boot_test.command(None, firmware, work, disk, logs[name], memory, start_unit(unit))
            watch(cmd, logs[name], sign, 240, work, out / f"{name}-{firmware}.png", firmware=firmware)
            print(logs[name].read_text(errors="replace")[-6000:])
        if not re.search(r"^WISOS-UNDO pass", logs["after-undo"].read_text(errors="replace"), re.M):
            found.append("a change to the system could not be undone")
        if not re.search(r"^WISOS-EARLIER pass", logs["undo"].read_text(errors="replace"), re.M):
            found.append("an earlier version of a file could not be brought back")
        return found + power(start, out, firmware, work)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("iso", type=Path)
    parser.add_argument("--firmware", choices=["bios", "uefi"], default="bios")
    parser.add_argument("--out", type=Path, default=Path("boot-results"))
    parser.add_argument("--only-power", action="store_true", help="install, then only the power cuts")
    args = parser.parse_args()
    if not args.iso.is_file():
        parser.error(f"{args.iso} does not exist")
    found = run(args.iso, args.firmware, args.out, only_power=args.only_power)
    print("FAIL: " + "; ".join(found) if found else f"PASS ({args.firmware})")
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main())
