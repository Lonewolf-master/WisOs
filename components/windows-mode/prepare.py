#!/usr/bin/env python3
"""Our changes to the source of Wild OS Windows mode. Run: prepare.py FOLDER

Every change must find its place, so a newer version cannot lose one silently.
"""
import re
import sys
from pathlib import Path

PACKAGES = ("wildos-ui", "wildos-rdp", "wildos-winmode")
# Notices of who wrote it stay as they are.
KEEP = re.compile(r"copyright|SPDX|licen[cs]e:|Maintainer|github\.com", re.I)


def change(file, old, new):
    text = file.read_text(encoding="utf-8")
    if text.count(old) != 1:
        sys.exit(f"{file}: expected once, found {text.count(old)} times: {old!r}")
    file.write_text(text.replace(old, new), encoding="utf-8")


def rename(folder):
    """What people see says WistOS. Names of programs and services stay."""
    changed = 0
    for file in sorted(folder.rglob("*")):
        if not file.is_file() or file.name in ("changelog", "copyright"):
            continue
        try:
            text = file.read_text(encoding="utf-8")
        except UnicodeDecodeError:
            continue  # a picture or a program
        new = "".join(line if KEEP.search(line) else line.replace("Wild OS", "WistOS") for line in text.splitlines(True))
        if new != text:
            file.write_text(new, encoding="utf-8")
            changed += 1
    if not changed:
        sys.exit(f"{folder}: nothing to rename")


def main():
    packages = Path(sys.argv[1]) / "packages"
    for name in PACKAGES:
        rename(packages / name)
    # Their fonts are a package of its own, and WistOS has its own fonts.
    change(packages / "wildos-ui/debian/control", " wildos-fonts,\n", "")
    winmode = packages / "wildos-winmode/winmode"
    # Their server is for Wild OS users. Fedora, who make the drivers, is
    # already the second place it looks.
    change(winmode / "setup.py", "    req = urllib.request.Request(VIRTIO_MIRROR,",
           "    return None\n    req = urllib.request.Request(VIRTIO_MIRROR,")
    # Microsoft blocks automatic downloads, and this passed itself off as a
    # browser. The user downloads the file on Microsoft's page instead.
    change(winmode / "msdl.py", "def fetch(bcp47):\n",
           'def fetch(bcp47):\n    raise Refused("Download Windows 11 on Microsoft\'s website, then choose the file here.")\n\n\n'
           "def _automatic_fetch(bcp47):\n")
    change(winmode / "setup.py", 'f"Microsoft didn\'t allow the download from here. ({e})"', "str(e)")


if __name__ == "__main__":
    main()
