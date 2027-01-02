#!/usr/bin/env python3
"""Moves an installed WisOs to the next main version of Debian, as a user would.

Installs the ISO, lets WisOs download the next version, and restarts. It must
install before the desktop, without network, and come back as the new version.
With --broken the installation fails half-way: then the old version must still
be there, untouched. With --cut early the power goes out while the copy is being
installed: the same must happen. With --cut late it goes out right after the two
systems changed places: the next start must finish the work. A letter in the home folder must survive all of it.
"""
import argparse
import base64
import re
import subprocess
import sys
import tempfile
import threading
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import boot_test
import install_test
import portable_test

PREPARE = r"""exec >/dev/ttyS0 2>&1
mkdir -p /run/new && mount -o ro /dev/disk/by-label/WISOSNEW /run/new && cp -r --no-preserve=ownership --preserve=mode /run/new/. /
systemctl daemon-reload; systemctl start wisos-starter-disk
mkdir -p /usr/share/wisos; echo '{"codename": "forky"}' >/usr/share/wisos/next.json
runuser -u wisos -- sh -c "echo dear diary >/home/wisos/letter.txt"
for ((i = 0; i < 30; i++)); do getent hosts deb.debian.org && break; sleep 2; done
/usr/lib/wisos/next-version check
if /usr/lib/wisos/next-version prepare; then
    grep PRETTY_NAME /etc/os-release; ls -l /etc/system-update
    # PackageKit hears of changed programs, as on any day, and must not cancel the move.
    gdbus call --system --dest org.freedesktop.PackageKit --object-path /org/freedesktop/PackageKit --timeout 20 --method org.freedesktop.PackageKit.StateHasChanged cache-update
    sleep 10
fi
if [ -L /etc/system-update ]; then
BREAK
    sync; echo "WISOS-NEXT ready"
else
    echo "WISOS-NEXT not-ready"
fi
"""
# apt stops after its first step: the system is then half old, half new.
BROKEN = """echo 'DPkg::Post-Invoke {"exit 1";};' >/etc/apt/apt.conf.d/99broken"""
# The virtual PC stops at once, without saving anything. Cuts itself, because a
# cut from outside at a fixed time once came after everything was finished.
CUT = {
    "early": """echo 'DPkg::Post-Invoke {"echo b >/proc/sysrq-trigger; sleep 60";};' >/etc/apt/apt.conf.d/99cut""",
    # Only the last step calls this program. The first time it cuts the power.
    "late": r"""dpkg-divert --local --rename --divert /usr/sbin/dpkg-reconfigure.real --add /usr/sbin/dpkg-reconfigure
printf '#!/bin/sh\nif [ ! -e /home/.cut ]; then touch /home/.cut; sync; echo b >/proc/sysrq-trigger; sleep 60; fi\nexec /usr/sbin/dpkg-reconfigure.real "$@"\n' >/usr/sbin/dpkg-reconfigure
chmod 755 /usr/sbin/dpkg-reconfigure""",
}
AFTER = r"""exec >/dev/ttyS0 2>&1
say() { if "${@:2}"; then echo "WISOS-NEXT $1 pass"; else echo "WISOS-NEXT $1 fail"; fi; }
sleep 25
cat /home/.wisos-next-version; uname -r
say version grep -qx "VERSION_CODENAME=WANTED" /etc/os-release
say kernel sh -c "uname -r | grep -q KERNEL"
say told grep -qx "RESULT" /home/.wisos-next-version
say letter grep -qx "dear diary" /home/wisos/letter.txt
say desktop systemctl is-active display-manager.service
say panel sh -c 'pgrep -u wisos -x "plasmashell|quickshell"'
say packages-whole test -z "$(dpkg --audit | tee /dev/stderr)"
say not-again sh -c "! ls -d /system-update /etc/system-update"
mkdir -p /run/top && mount -o subvolid=5 "$(findmnt -nvo SOURCE /)" /run/top && ls /run/top
say one-system sh -c "! ls -d /run/top/@next /run/top/@before-move"
systemctl --failed --plain --no-legend
journalctl -b --no-pager -o cat -u wisos-earlier-versions.service | tail -n 15
echo "WISOS-NEXT done"
"""
CHECKS = 9


def unit(script):
    encoded = base64.b64encode(script.encode()).decode()
    return (f"[Unit]\nDescription=WisOs test\nAfter=display-manager.service network-online.target\n[Service]\n"
            f"ExecStart=/bin/bash -c 'echo {encoded} | base64 -d >/run/next-check; bash /run/next-check'\n")


def run(iso, firmware, out, broken, cut, on_ssd):
    out = out.resolve()
    out.mkdir(parents=True, exist_ok=True)
    logs = {name: out / (f"{name}.log" if on_ssd else f"{name}-{firmware}.log") for name in ("live", "install", "prepare", "move", "back", "after")}
    for log in logs.values():
        log.write_text("")
    with tempfile.TemporaryDirectory(prefix="wisos-next-", dir=out) as tmp:
        work = Path(tmp)
        disk, new, host = work / "target.img", work / "new.iso", work / "host.img"
        with disk.open("wb") as file:
            file.truncate(portable_test.SSD_SIZE if on_ssd else install_test.DISK_SIZE)
        if on_ssd:
            untouched = boot_test.make_host_disk(host)
            if not portable_test.make(iso, out, work, disk, host, boot_test.tree.files()):
                return ["the SSD was not made"]
        else:
            problem = install_test.install(iso, firmware, out, work, disk, logs)
            if problem:
                return [problem]
        subprocess.run(["xorriso", "-as", "mkisofs", "-quiet", "-R", "-V", "WISOSNEW", "-o", new, boot_test.tree.files()], check=True)

        def start(name, pattern, minutes, script=None, network=False, extra=()):
            print(f"== {name}")
            if on_ssd:  # behind the disk password, which is typed
                text = portable_test.start(work, out, name, disk, host, script, pattern, extra, minutes=minutes, network=network)
                return re.search(pattern, text, re.M)
            cmd = boot_test.command(None, firmware, work, disk, logs[name], 4096, [*extra, *(install_test.start_unit(unit(script)) if script else [])])
            if network:
                cmd[cmd.index("-nic") + 1] = "user,model=virtio-net-pci"
            found = install_test.watch(cmd, logs[name], pattern, minutes * 60, work, out / f"{name}-{firmware}.png", firmware=firmware)
            print(logs[name].read_text(errors="replace")[-6000:])
            return found

        script = PREPARE.replace("BREAK", BROKEN if broken else CUT.get(cut, ":"))
        ready = start("prepare", r"^WISOS-NEXT (ready|not-ready)", 40, script, network=True,
                      extra=["-drive", f"file={new},format=raw,if=virtio,readonly=on"])
        if ready is None or ready.group(1) != "ready":
            return ["the next version was not downloaded"]

        # No network and none of our test units: this start belongs to WisOs. It restarts
        # by itself, which ends the virtual PC. Two pictures show what the user sees.
        def look(number):
            try:
                boot_test.screenshot(work / "qmp", out / f"moving-{number}-{firmware}.png")
            except (OSError, ValueError) as error:
                print(f"Picture {number} failed: {error}")
        eyes = [threading.Timer(60 * minute, look, (minute,)) for minute in (1, 4)]
        for eye in eyes:
            eye.start()
        began = time.monotonic()
        start("move", r"^never$", 75)
        print(f"The move ran {(time.monotonic() - began) / 60:.1f} minutes")
        if cut:
            # This start puts things in order and restarts. Otherwise the cut proved nothing.
            began = time.monotonic()
            start("back", r"^never$", 20)
            if time.monotonic() - began > 19 * 60:
                return ["the power was not cut in the middle, or the next start did not deal with it"]
        for eye in eyes:
            eye.cancel()

        stays = broken or cut == "early"
        script = AFTER.replace("WANTED", "trixie" if stays else "forky").replace("KERNEL", "deb13" if stays else "deb14").replace("RESULT", "failed" if stays else "done")
        start("after", r"^WISOS-NEXT done", 10, script)
        if on_ssd and boot_test.digest(host) != untouched:
            return ["the internal disk of the PC was changed"]
    checks = dict(re.findall(r"^WISOS-NEXT (\S+) (pass|fail)\s*$", logs["after"].read_text(errors="replace"), re.M))
    problems = [name for name, result in checks.items() if result == "fail"]
    if len(checks) != CHECKS:
        problems.append(f"{len(checks)} of {CHECKS} checks reported")
    return problems


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("iso", type=Path)
    parser.add_argument("--firmware", choices=["bios", "uefi"], default="uefi")
    parser.add_argument("--out", type=Path, default=Path("boot-results"))
    parser.add_argument("--broken", action="store_true")
    parser.add_argument("--cut", choices=["early", "late"])
    parser.add_argument("--ssd", action="store_true", help="on an encrypted portable SSD, whose kernels lie outside the system")
    args = parser.parse_args()
    problems = run(args.iso, args.firmware, args.out, args.broken, args.cut, args.ssd)
    print("FAIL: " + "; ".join(problems) if problems else "PASS")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
