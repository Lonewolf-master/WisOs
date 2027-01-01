#!/usr/bin/env python3
"""Boot an ISO in QEMU without a network and wait for the image's self-test.

Also attaches a second disk that stands in for a borrowed PC's internal drive,
and fails if the image writes to it (requirement WOS-FR-010).
"""
import argparse
import base64
import hashlib
import json
import os
import platform
import re
import shutil
import socket
import subprocess
import sys
import tempfile
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import tree

REQUIRED = {"our-name", "release", "desktop", "style", "style-switch", "theme-files", "firewall", "firewall-service", "apparmor", "network-manager",
            "installer", "disk-encryption-tool", "hardware-check", "window", "island", "snap-layouts", "first-start", "installer-features", "install-question", "guest", "help-tools", "backup", "crashes", "crash-message", "our-windows", "places", "keyboard-only",
            "document-fonts", "all-letters", "programs-from-elsewhere", "screen-reader", "printing", "compressed-memory", "security-updates",
            "settings-pages", "system-tools", "works-offline", "accounts", "browser"}
OVMF = Path("/usr/share/OVMF")
AAVMF = Path("/usr/share/AAVMF")  # the same for ARM64


def parse(log):
    checks = dict(re.findall(r"^WISOS-CHECK (\S+) (pass|fail)\s*$", log, re.M))
    result = re.search(r"^WISOS-RESULT (pass|fail)\s*$", log, re.M)
    return checks, result.group(1) if result else None


def verdict(log, required=REQUIRED):
    """Return a list of problems. An empty list means the image passed."""
    checks, result = parse(log)
    if result is None:
        return ["the image never reported a result"]
    found = [f"check failed: {n}" for n, v in sorted(checks.items()) if v == "fail"]
    found += [f"check missing: {n}" for n in sorted(required - checks.keys())]
    if result == "fail" and not found:
        found.append("the image reported failure")
    return found


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def make_host_disk(path):
    path.write_bytes(b"WISOS-HOST-DISK" * (64 * 1024 * 1024 // 16))
    if shutil.which("mkswap"):  # a tempting target: Linux may use swap space it finds
        subprocess.run(["mkswap", path], check=True, capture_output=True)
    return digest(path)


def talk(sock_path, *commands):
    """Sends commands to QEMU, one after the other."""
    with socket.socket(socket.AF_UNIX) as s:
        s.settimeout(10)
        s.connect(str(sock_path))
        stream = s.makefile("rw")
        stream.readline()
        for command in ({"execute": "qmp_capabilities"}, *commands):
            stream.write(json.dumps(command) + "\n")
            stream.flush()
            while not {"return", "error"} & json.loads(stream.readline()).keys():
                pass


def screenshot(sock_path, target):
    talk(sock_path, {"execute": "screendump", "arguments": {"filename": str(target), "format": "png"}})


def click(sock_path, x, y, how=""):
    """Clicks the left mouse button, "twice", or the "right" one. x and y are thousandths of the screen."""
    def send(*events):
        talk(sock_path, {"execute": "input-send-event", "arguments": {"events": list(events)}})

    send(*({"type": "abs", "data": {"axis": axis, "value": value * 32767 // 1000}}
           for axis, value in (("x", x), ("y", y))))
    for down in (True, False) * (2 if how == "twice" else 1):
        time.sleep(0.08 if how == "twice" else 0.3)
        send({"type": "btn", "data": {"button": "right" if how == "right" else "left", "down": down}})


def press(sock_path, names):
    """Presses one key after the other. "pause" waits, so a menu can open."""
    for name in names:
        if name == "pause":
            time.sleep(2 if os.access("/dev/kvm", os.R_OK | os.W_OK) else 20)
        else:
            talk(sock_path, {"execute": "send-key", "arguments": {"keys": [{"type": "qcode", "data": one} for one in name.split("+")]}})
            time.sleep(0.2)


def requests(log):
    """What the test inside the image asks us to do from outside."""
    return re.findall(r"^WISOS-ASK (picture [a-z-]+|click \d+ \d+(?: twice| right)?|keys [a-z0-9_+ ]+?)\s*$", log, re.M)


def fulfil(log, answered, sock_path, out, firmware):
    """Does what is newly asked in the log. Returns how many were done so far."""
    asked = requests(log)
    for request in asked[answered:]:
        what, *values = request.split()
        try:
            if what == "picture":
                # On a slow virtual PC the screen may be asleep. Shift wakes it and does nothing else.
                talk(sock_path, {"execute": "send-key", "arguments": {"keys": [{"type": "qcode", "data": "shift"}]}})
                time.sleep(1 if os.access("/dev/kvm", os.R_OK | os.W_OK) else 10)
                screenshot(sock_path, out / f"{values[0]}-{firmware}.png")
            elif what == "keys":
                press(sock_path, values)
            else:
                click(sock_path, int(values[0]), int(values[1]), *values[2:])
        except (OSError, ValueError) as error:
            print(f"{request} failed: {error}")
    return len(asked)


def command_arm64(iso, work, disk, serial, memory, extra=()):
    """A virtual ARM64 PC. It starts from the ISO as from a USB stick."""
    shutil.copy(AAVMF / "AAVMF_VARS.fd", work / "vars.fd")
    cmd = ["qemu-system-aarch64", "-machine", "virt", "-smp", str(min(4, os.cpu_count())), "-m", str(memory),
           "-display", "none", "-device", "virtio-gpu-pci", "-nic", "none", "-no-reboot",
           # Enough sockets. Otherwise QEMU adds a USB hub, and the PC cannot find the stick behind it.
           "-device", "qemu-xhci,p2=8,p3=8", "-device", "usb-tablet", "-device", "usb-kbd",
           # The self-test writes to the first serial port of a PC, which "virt" lacks.
           "-serial", f"file:{serial}.console", "-chardev", f"file,id=results,path={serial}", "-device", "pci-serial,chardev=results",
           "-qmp", f"unix:{work}/qmp,server,nowait",
           "-drive", f"file={disk},format=raw,if=virtio",
           "-drive", f"if=pflash,format=raw,readonly=on,file={AAVMF}/AAVMF_CODE.fd", "-drive", f"if=pflash,format=raw,file={work}/vars.fd",
           *extra]
    if iso:
        cmd += ["-drive", f"if=none,id=stick,format=raw,readonly=on,file={iso}", "-device", "usb-storage,drive=stick,bootindex=1"]
    if platform.machine() == "aarch64" and os.access("/dev/kvm", os.R_OK | os.W_OK):
        return [*cmd, "-enable-kvm", "-cpu", "host"]
    print("No hardware help for ARM64 here; this will be very slow.")
    return [*cmd, "-cpu", "max,pauth-impdef=on"]


def is_arm64(iso):
    return "arm64" in Path(iso).name


def command(iso, firmware, work, disk, serial, memory, extra=(), arm64=False):
    if arm64 or iso and is_arm64(iso):
        return command_arm64(iso, work, disk, serial, memory, extra)
    cmd = ["qemu-system-x86_64", "-machine", "q35", "-smp", "2", "-m", str(memory),
           "-display", "none", "-vga", "std", "-nic", "none", "-no-reboot",
           "-device", "qemu-xhci", "-device", "usb-tablet",
           "-serial", f"file:{serial}", "-qmp", f"unix:{work}/qmp,server,nowait",
           "-drive", f"file={disk},format=raw,if=virtio",
           *extra]
    if iso:
        cmd += ["-drive", f"file={iso},media=cdrom,readonly=on", "-boot", "d"]
    if os.access("/dev/kvm", os.R_OK | os.W_OK):
        cmd += ["-enable-kvm", "-cpu", "host"]
    else:
        print("Warning: no KVM access; this will be very slow.")
    if firmware == "uefi":
        shutil.copy(OVMF / "OVMF_VARS_4M.fd", work / "vars.fd")
        cmd += ["-drive", f"if=pflash,format=raw,readonly=on,file={OVMF}/OVMF_CODE_4M.fd",
                "-drive", f"if=pflash,format=raw,file={work}/vars.fd"]
    return cmd


def refresh(work):
    """QEMU options that put our newest files over those in a finished ISO.

    Saves a full build while fixing one of our own scripts. New packages and
    build steps still need one.
    """
    disc = work / "new.iso"
    subprocess.run(["xorriso", "-as", "mkisofs", "-quiet", "-R", "-V", "WISOSNEW", "-o", disc, tree.files()], check=True)
    unit = ("[Service]\nExecStartPre=/bin/sh -c 'mkdir -p /run/new && mount -o ro /dev/disk/by-label/WISOSNEW /run/new"
            " && cp -r --no-preserve=ownership --preserve=mode /run/new/. /; systemctl daemon-reload; systemctl restart wisos-installer-features.service'\n")
    encoded = base64.b64encode(unit.encode()).decode()
    return ("-drive", f"file={disc},format=raw,if=virtio,readonly=on", "-smbios",
            f"type=11,value=io.systemd.credential.binary:systemd.unit-dropin.wisos-selftest.service={encoded}")


def run(iso, firmware="bios", timeout=900, out=Path("boot-results"), memory=4096,
        required=REQUIRED, settle=8, extra=()):
    out = Path(out).resolve()
    out.mkdir(parents=True, exist_ok=True)
    serial = out / f"serial-{firmware}.log"
    serial.write_text("")
    with tempfile.TemporaryDirectory(prefix="wisos-boot-") as tmp:
        work = Path(tmp)
        host_disk = work / "host.img"
        before = make_host_disk(host_disk)
        vm = subprocess.Popen(command(Path(iso).resolve(), firmware, work, host_disk, serial, memory, extra))
        found, started, answered = [], time.monotonic(), 0
        try:
            while parse(serial.read_text(errors="replace"))[1] is None:
                if vm.poll() is not None:
                    found.append(f"QEMU stopped early (code {vm.returncode})")
                    break
                if time.monotonic() - started > timeout:
                    found.append(f"no result within {timeout} seconds")
                    break
                answered = fulfil(serial.read_text(errors="replace"), answered, work / "qmp", out, firmware)
                time.sleep(1)
            print(f"Waited {time.monotonic() - started:.0f} s")
            if vm.poll() is None:
                time.sleep(settle)  # let the desktop finish drawing
                try:
                    screenshot(work / "qmp", out / f"screen-{firmware}.png")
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
        log = serial.read_text(errors="replace")
        print(log)
        if not found:
            found = verdict(log, required)
        if digest(host_disk) != before:
            found.append("the image wrote to the host's internal disk")
    return found


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("iso", type=Path)
    parser.add_argument("--firmware", choices=["bios", "uefi"], default="bios")
    parser.add_argument("--timeout", type=int, default=900)
    parser.add_argument("--out", type=Path, default=Path("boot-results"))
    parser.add_argument("--android", type=Path, metavar="FOLDER",
                        help="also set up Android from the zip files in FOLDER, and install an app in it")
    parser.add_argument("--refresh", action="store_true", help="use this folder's own files instead of the ISO's")
    args = parser.parse_args()
    if not args.iso.is_file():
        parser.error(f"{args.iso} does not exist")
    more = {}
    if args.android:
        disc = args.android.resolve() / "disc.iso"
        subprocess.run(["xorriso", "-as", "mkisofs", "-quiet", "-R", "-V", "ANDROIDFILES", "-o", disc,
                        *args.android.resolve().glob("*.zip"), args.android.resolve() / "test.apk"], check=True)
        more = {"memory": 12288, "required": REQUIRED | {"android"},
                "extra": ("-fw_cfg", "name=opt/wisos/test,string=android",
                          "-drive", f"file={disc},format=raw,if=virtio,readonly=on")}
    with tempfile.TemporaryDirectory(prefix="wisos-refresh-") as tmp:
        if args.refresh:
            more["extra"] = (*more.get("extra", ()), *refresh(Path(tmp)))
        found = run(args.iso, args.firmware, args.timeout, args.out, **more)
    print("FAIL: " + "; ".join(found) if found else f"PASS ({args.firmware})")
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main())
