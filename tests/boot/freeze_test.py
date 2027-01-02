#!/usr/bin/env python3
"""Does the desktop freeze when the size of text changes while Android is open?

Twice the Android test ended with a black screen at that step. This changes the
size again and again, first without Android and then with it. If the desktop stops
answering, it writes down where it hangs.

    python3 tests/boot/freeze_test.py out/wisos-amd64.iso android-files
"""
import argparse
import base64
import re
import subprocess
import sys
import tempfile
from pathlib import Path

import boot_test
import install_test

SCRIPT = r"""
exec >/dev/ttyS0 2>&1
as_user() { runuser -u wisos -- env XDG_RUNTIME_DIR=/run/user/$(id -u wisos) WAYLAND_DISPLAY=wayland-0 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$(id -u wisos)/bus XDG_CURRENT_DESKTOP=KDE "$@"; }
until pgrep -u wisos -x 'plasmashell|quickshell' >/dev/null; do sleep 2; done; sleep 15
# The same image with our window frame, or with KDE's, to tell whether the frame matters.
if [ "FRAME" = kde ]; then
  as_user kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key library org.kde.breeze
  as_user kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key theme Breeze
  as_user busctl --user call org.kde.KWin /KWin org.kde.KWin reconfigure; sleep 3
fi
echo "FREEZE-INFO frame: $(as_user kreadconfig6 --file kwinrc --group org.kde.kdecoration2 --key theme)"
busy() { a=$(awk '{print $14+$15}' /proc/$(pgrep -o -x kwin_wayland)/stat); sleep 10; b=$(awk '{print $14+$15}' /proc/$(pgrep -o -x kwin_wayland)/stat); echo "FREEZE-INFO $1: KWin uses $(((b - a) / 10))% of a processor, $(errors) framebuffer errors"; }
output="$(as_user timeout 10 kscreen-doctor -j | python3 -c 'import json, sys; print(next(o["name"] for o in json.load(sys.stdin)["outputs"] if o["enabled"]))')"
echo "FREEZE-INFO screen $output, $(dpkg-query -W -f '${Package} ${Version}; ' kwin-wayland waydroid libkscreen-bin)"
where() {
  pid=$(pgrep -o -x kwin_wayland)
  echo "FREEZE-INFO processes: $(ps -C kwin_wayland,Xwayland,plasmashell,quickshell,kscreen-doctor -o comm=,stat=,pcpu=,wchan= | tr '\n' ';')"
  cat /proc/$pid/task/*/stack | grep -vE 'do_syscall|entry_SYSCALL' | sort | uniq -c | sort -rn | head -12
  dmesg | tail -n 12
  journalctl -b --no-pager -o cat _COMM=kwin_wayland | tail -n 15
  # Ends it with a record of every thread, as after a crash.
  kill -ABRT $pid; sleep 25; coredumpctl --no-pager info kwin_wayland | sed -n '/Message:/,$p' | head -n 150
}
size_now() { as_user timeout 15 kscreen-doctor -j 2>/dev/null | python3 -c 'import json, sys; print(format(next(o["scale"] for o in json.load(sys.stdin)["outputs"] if o["enabled"]), "g"))' 2>/dev/null; }
errors() { journalctl -b --no-pager -o cat _COMM=kwin_wayland | grep -c 'Failed to create framebuffer'; }
rounds() { # NAME COUNT
  late=0 refused=0 before=$(errors)
  for ((i = 1; i <= $2; i++)); do
    for size in 1.25 1; do
      good=""
      for try in 1 2 3; do
        as_user timeout 20 kscreen-doctor "output.$output.scale.$size" >/dev/null 2>&1; a=$?
        # Late is not frozen: it gets 20 seconds before it is asked again.
        for ((s = 0; s < 10; s++)); do sleep 2; now="$(size_now)"; [ "$now" = "$size" ] && good=1 && break; done
        [ "$good" ] && break
        refused=$((refused + 1)); echo "FREEZE-INFO $1 round $i: size $size not taken in 20 s (answer $a, now ${now:-nothing})"
      done
      [ "$good" ] && ((s > 0)) && late=$((late + 1))
      if [ -z "$good" ]; then
        echo "WISOS-ASK picture stuck-$1"; sleep 4
        if [ -z "$now" ]; then kind=froze; else kind=refuses; fi
        echo "FREEZE-RESULT $1 $kind at round $i, size $size (answer $a, now ${now:-nothing})"
        where; echo "FREEZE-DONE"; exit
      fi
    done
    ((i % 5 == 1)) && echo "WISOS-ASK picture $1-$i" && sleep 3
  done
  echo "FREEZE-INFO $1: $late late, $refused refused, $(($(errors) - before)) framebuffer errors"
  echo "FREEZE-RESULT $1 good $2 rounds"
}
as_user systemd-run --user --collect --setenv=WAYLAND_DISPLAY kate --block; sleep 8
busy "one window"; echo "WISOS-ASK picture frame"; sleep 3
rounds alone 8
mkdir -p /run/android-files; mount -o ro /dev/disk/by-label/ANDROIDFILES /run/android-files
/usr/lib/wisos/android-setup /run/android-files >/run/setup.log 2>&1 || { tail /run/setup.log; echo "FREEZE-RESULT android did not start"; echo "FREEZE-DONE"; exit; }
as_user systemd-run --user --collect --unit=wisos-android --setenv=WAYLAND_DISPLAY waydroid session start
for ((i = 0; i < 130; i++)); do [ "$(as_user waydroid prop get sys.boot_completed)" = 1 ] && break; sleep 3; done
as_user waydroid app launch com.android.settings; sleep 20
echo "WISOS-ASK picture android"; sleep 4
busy "with Android"
klipper() { as_user timeout 10 busctl --user call org.kde.klipper /klipper org.kde.klipper.klipper "$@"; }
as_user wisos-android clipboard on
for ((i = 1; i <= 15; i++)); do
  waydroid shell -- service call waydroidclipboard 1 s16 "copied$i" | cat >/dev/null; sleep 1
  got="$(klipper getClipboardContents)"
  case "$got" in *"copied$i\""*) ;; *) echo "FREEZE-INFO copy $i did not arrive: ${got:-no answer}, size now $(size_now)" ;; esac
done
rounds android 15
echo "FREEZE-DONE"
"""


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("iso", type=Path)
    parser.add_argument("android", type=Path)
    parser.add_argument("--frame", choices=["ours", "kde"], default="ours")
    parser.add_argument("--out", type=Path, default=Path("boot-results"))
    args = parser.parse_args()
    out = args.out.resolve()
    out.mkdir(parents=True, exist_ok=True)
    log = out / "freeze.log"
    log.write_text("")
    encoded = base64.b64encode(SCRIPT.replace("FRAME", args.frame).encode()).decode()
    unit = ("[Unit]\nDescription=WisOs freeze test\nAfter=display-manager.service\n[Service]\n"
            f"ExecStart=/bin/bash -c 'echo {encoded} | base64 -d >/run/freeze; bash /run/freeze'\n")
    quiet = "type=11,value=io.systemd.credential:systemd.unit-dropin.wisos-selftest.service=[Unit]\nConditionPathExists=/never\n"
    with tempfile.TemporaryDirectory(prefix="wisos-freeze-", dir=out) as tmp:
        work = Path(tmp)
        disk, disc = work / "host.img", work / "disc.iso"
        boot_test.make_host_disk(disk)
        subprocess.run(["xorriso", "-as", "mkisofs", "-quiet", "-R", "-V", "ANDROIDFILES", "-o", disc, *args.android.resolve().glob("*.zip")], check=True)
        cmd = boot_test.command(args.iso.resolve(), "bios", work, disk, log, 12288, [
            "-drive", f"file={disc},format=raw,if=virtio,readonly=on", "-smbios", quiet, *install_test.start_unit(unit)])
        install_test.watch(cmd, log, r"^FREEZE-DONE", 1500, work, out / "end.png", firmware="bios")
    text = log.read_text(errors="replace")
    print(text)
    good = re.findall(r"^FREEZE-RESULT (\S+) good", text, re.M)
    print("PASS" if good == ["alone", "android"] else "FAIL: see FREEZE-RESULT")
    return 0 if good == ["alone", "android"] else 1


if __name__ == "__main__":
    sys.exit(main())
