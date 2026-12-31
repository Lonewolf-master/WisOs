#!/usr/bin/env python3
"""One SSD, two kinds of PC. Three steps on three different computers, which hand
the SSD (a file) on to each other:

  both_test.py make ISO SSD   an AMD64 PC makes it, starts it and writes a letter
  both_test.py add ISO SSD    an ARM64 PC adds its system, starts it, reads the
                              letter and writes one of its own
  both_test.py back ISO SSD   the AMD64 PC still starts and finds both letters
"""
import argparse
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import boot_test
import portable_test

SAY = r"""say() { if "${@:2}"; then echo "WISOS-PORTABLE $1 pass"; else echo "WISOS-PORTABLE $1 fail"; fi; }
sleep 20
echo "WISOS-INFO $(uname -m), $(findmnt -nvo SOURCE /)"
here=/home/wisos/Documents
say own-system test "$(findmnt -nvo SOURCE /)" = "/dev/mapper/wisos-$(dpkg --print-architecture)"
"""
END = "\nsync\necho WISOS-STEP done\nsystemctl poweroff\n"
STEPS = {
    "make": (2, SAY + r"""echo "from AMD64" >$here/first.txt; chown wisos: $here/first.txt
say written test -s $here/first.txt"""),
    "add": (6, SAY + r"""grep first /etc/fstab; findmnt -R /home
say reads-the-first-letter grep -qx "from AMD64" $here/first.txt
echo "from ARM64" >$here/second.txt; chown wisos: $here/second.txt
say settings-stay-apart sh -c "! findmnt /home/wisos/.config"
say files-shared findmnt $here
say desktop systemctl is-active display-manager.service
say no-failures test -z "$(systemctl --failed --plain --no-legend | tee /dev/stderr)" """),
    "back": (4, SAY + r"""say reads-both-letters sh -c "grep -qx 'from AMD64' $here/first.txt && grep -qx 'from ARM64' $here/second.txt"
say desktop systemctl is-active display-manager.service
say no-failures test -z "$(systemctl --failed --plain --no-legend | tee /dev/stderr)" """)}


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("step", choices=STEPS)
    parser.add_argument("iso", type=Path)
    parser.add_argument("ssd", type=Path)
    parser.add_argument("--out", type=Path, default=Path("boot-results"))
    args = parser.parse_args()
    out, ssd, arm64 = args.out.resolve(), args.ssd.resolve(), boot_test.is_arm64(args.iso)
    out.mkdir(parents=True, exist_ok=True)
    if args.step == "make":
        with ssd.open("wb") as file:
            file.truncate(portable_test.SSD_SIZE)
    problems = []
    with tempfile.TemporaryDirectory(prefix="wisos-both-", dir=out) as tmp:
        work = Path(tmp)
        host = work / "host.img"
        before = boot_test.make_host_disk(host)
        if args.step != "back" and not portable_test.make(args.iso, out, work, ssd, host, boot_test.tree.files(), ("add",) if args.step == "add" else ()):
            problems.append("the SSD was not made")
        else:
            expected, script = STEPS[args.step]
            text = portable_test.start(work, out, args.step, ssd, host, script + END, r"reboot: Power down|^WISOS-NEVER", arm64=arm64)
            problems += portable_test.portable_problems(text, args.step, expected)
        if boot_test.digest(host) != before:
            problems.append("the internal disk was changed")
    print("FAIL: " + "; ".join(problems) if problems else "PASS")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
