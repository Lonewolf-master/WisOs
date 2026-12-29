#!/usr/bin/env python3
"""Install WistOS on an empty virtual disk with no network, then start it from there.

The test's instructions reach the VM through QEMU and a small second disc, so
the image itself contains no way to start an unattended, disk-erasing install.
"""
import argparse
import base64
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
Description=WistOS install test
After=display-manager.service
[Service]
Type=oneshot
ExecStart=/bin/mkdir -p /run/wistos-test
ExecStart=/bin/mount -o ro /dev/disk/by-label/WISTOSTEST /run/wistos-test
ExecStart=/bin/bash /run/wistos-test/install.sh
"""
CHECK_UNIT = """[Unit]
Description=WistOS self-test on the installed system
After=display-manager.service
[Service]
ExecStart=/usr/lib/wistos/selftest
"""
# Changes the system after a snapshot and undoes that. The next start must not
# have the change, and must still have the personal file.
UNDO_UNIT = """[Unit]
Description=WistOS undo test
After=multi-user.target
[Service]
Type=oneshot
StandardOutput=file:/dev/ttyS0
StandardError=inherit
ExecStart=/bin/bash -c 'findmnt -no SOURCE,FSROOT /; /usr/lib/wistos/snapshot "undo test" || cat /run/wistos-snapshot.log; \
  touch /etc/wistos-changed /home/wistos/personal; device=$$(findmnt -nvo SOURCE /); \
  timeshift --list --btrfs --scripted --snapshot-device $$device; \
  name=$$(timeshift --list --btrfs --scripted --snapshot-device $$device | grep "undo test" | grep -oE "[0-9]{4}(-[0-9]{2}){2}_[0-9]{2}(-[0-9]{2}){2}" | tail -1); \
  echo "WISTOS-INFO going back to $$name"; \
  timeshift --restore --btrfs --scripted --yes --skip-grub --snapshot-device $$device --snapshot "$$name"; sync; echo WISTOS-UNDONE'
"""
AFTER_UNIT = """[Unit]
Description=WistOS check after undo
After=display-manager.service
[Service]
Type=oneshot
StandardOutput=file:/dev/ttyS0
ExecStart=/bin/bash -c 'sleep 5; if [[ ! -e /etc/wistos-changed && -e /home/wistos/personal ]] && systemctl is-active display-manager.service; then echo WISTOS-UNDO pass; else ls -l /etc/wistos-changed /home/wistos; echo WISTOS-UNDO fail; fi'
"""


def start_unit(text):
    """QEMU options that make systemd in the VM run one extra unit."""
    options = []
    for name, value in (("systemd.extra-unit.wistos-test.service", text),
                        ("systemd.unit-dropin.graphical.target", "[Unit]\nWants=wistos-test.service\n")):
        encoded = base64.b64encode(value.encode()).decode()
        options += ["-smbios", f"type=11,value=io.systemd.credential.binary:{name}={encoded}"]
    return options


def watch(cmd, log, pattern, timeout, work, picture, settle=8, firmware="bios", asking=None):
    """Run a VM until the log matches. Return the match, or None.

    asking is the log with requests for pictures and clicks, if it is another one.
    """
    vm = subprocess.Popen(cmd)
    started = time.monotonic()
    found, answered = None, 0
    try:
        while found is None and vm.poll() is None and time.monotonic() - started < timeout:
            time.sleep(2)
            text = log.read_text(errors="replace")
            answered = boot_test.fulfil((asking or log).read_text(errors="replace"), answered, work / "qmp", picture.parent, firmware)
            found = re.search(pattern, text, re.M)
        print(f"Waited {time.monotonic() - started:.0f} s")
        if vm.poll() is None:
            time.sleep(settle)
            try:
                boot_test.screenshot(work / "qmp", picture)
            except (OSError, ValueError) as error:
                print(f"Screenshot failed: {error}")
    finally:
        if vm.poll() is None:
            vm.terminate()
            try:
                vm.wait(15)
            except subprocess.TimeoutExpired:
                vm.kill()
                vm.wait()
    return found


def run(iso, firmware, out, memory=4096):
    out = Path(out).resolve()
    out.mkdir(parents=True, exist_ok=True)
    logs = {n: out / f"{n}-{firmware}.log" for n in ("live", "install", "installed", "undo", "after-undo")}
    for log in logs.values():
        log.write_text("")
    with tempfile.TemporaryDirectory(prefix="wistos-install-", dir=out) as tmp:
        work = Path(tmp)
        disk = work / "target.img"
        with disk.open("wb") as f:
            f.truncate(DISK_SIZE)
        payload = work / "test.iso"
        subprocess.run(["xorriso", "-as", "mkisofs", "-quiet", "-R", "-V", "WISTOSTEST",
                        "-o", str(payload), str(GUEST)], check=True)
        extra = ["-serial", f"file:{logs['install']}", "-drive", f"file={payload},media=cdrom,readonly=on",
                 *start_unit(INSTALL_UNIT)]
        cmd = boot_test.command(Path(iso).resolve(), firmware, work, disk, logs["live"], memory, extra)
        done = watch(cmd, logs["install"], r"^WISTOS-INSTALL (pass|fail)", 1200, work,
                     out / f"install-{firmware}.png", firmware=firmware, asking=logs["live"])
        print(logs["install"].read_text(errors="replace"))
        if done is None or done.group(1) != "pass":
            return ["the installer failed" if done else "the installer never finished"]

        cmd = boot_test.command(None, firmware, work, disk, logs["installed"], memory, start_unit(CHECK_UNIT))
        watch(cmd, logs["installed"], r"^WISTOS-RESULT (pass|fail)", 420, work,
              out / f"installed-{firmware}.png", firmware=firmware)
        text = logs["installed"].read_text(errors="replace")
        print(text)
        found = [f"installed system: {problem}" for problem in boot_test.verdict(text)]

        for name, unit, sign in (("undo", UNDO_UNIT, r"^WISTOS-UNDONE|reboot: "), ("after-undo", AFTER_UNIT, r"^WISTOS-UNDO (pass|fail)")):
            cmd = boot_test.command(None, firmware, work, disk, logs[name], memory, start_unit(unit))
            watch(cmd, logs[name], sign, 240, work, out / f"{name}-{firmware}.png", firmware=firmware)
            print(logs[name].read_text(errors="replace")[-6000:])
        if not re.search(r"^WISTOS-UNDO pass", logs["after-undo"].read_text(errors="replace"), re.M):
            found.append("a change to the system could not be undone")
        return found


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("iso", type=Path)
    parser.add_argument("--firmware", choices=["bios", "uefi"], default="bios")
    parser.add_argument("--out", type=Path, default=Path("boot-results"))
    args = parser.parse_args()
    if not args.iso.is_file():
        parser.error(f"{args.iso} does not exist")
    found = run(args.iso, args.firmware, args.out)
    print("FAIL: " + "; ".join(found) if found else f"PASS ({args.firmware})")
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main())
