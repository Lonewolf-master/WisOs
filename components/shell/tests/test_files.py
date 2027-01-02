#!/usr/bin/env python3
"""What Files asks besides the folder itself, with real files in a folder of its own."""
import json
import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

ENGINE = Path(__file__).resolve().parents[2] / "engine"
PRETEND = """#!/bin/bash
echo "${0##*/} $*" >>"$HOME/asked"
[[ ! -f "$HOME/said-${0##*/}" ]] || cat "$HOME/said-${0##*/}"
"""
# Only for a PC without the package "attr"; GitHub tests with the real ones.
READER = """#!/usr/bin/env python3
import os, sys
sys.stdout.buffer.write(os.getxattr(sys.argv[-1], sys.argv[sys.argv.index("--name") + 1]))
"""
WRITER = """#!/usr/bin/env python3
import os, sys
words = sys.argv
if "--remove" in words:
    os.removexattr(words[-1], words[words.index("--remove") + 1])
else:
    os.setxattr(words[-1], words[words.index("--name") + 1], bytes.fromhex(words[words.index("--value") + 1][2:]))
"""


@unittest.skipUnless(shutil.which("cargo"), "needs Rust")
class Files(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        folder = tempfile.TemporaryDirectory()
        cls.addClassCleanup(folder.cleanup)
        subprocess.run([ENGINE / "build.sh", folder.name], check=True)
        cls.tool = Path(folder.name) / "usr/lib/wisos/shell-files"

    def setUp(self):
        # Not in /tmp, which on some PCs has no labels.
        tmp = tempfile.TemporaryDirectory(dir=Path(__file__).parent)
        self.addCleanup(tmp.cleanup)
        self.home = Path(tmp.name)
        side = tempfile.TemporaryDirectory()
        self.addCleanup(side.cleanup)
        self.side = Path(side.name)
        (self.side / "mime").mkdir()
        (self.side / "mime/globs2").write_text("# rules\n50:text/plain:*.txt\n50:application/pdf:*.pdf\n50:application/gzip:*.gz\n50:application/x-compressed-tar:*.tar.gz\n50:text/x-c++src:*.C:cs\n50:text/x-csrc:*.c\n")
        tools = {name: PRETEND for name in ("lsblk", "udisksctl", "kwriteconfig6")}
        if not shutil.which("getfattr"):
            tools |= {"getfattr": READER, "setfattr": WRITER}
        for name, text in tools.items():
            (self.side / name).write_text(text)
            (self.side / name).chmod(0o755)

    def run_tool(self, *words):
        (self.side / "asked").write_text("")
        done = subprocess.run([self.tool, *words], capture_output=True, text=True, check=False, env={
            "PATH": f"{self.side}:{os.environ['PATH']}", "HOME": str(self.side), "XDG_CONFIG_HOME": str(self.side), "XDG_DATA_HOME": str(self.side), "XDG_DATA_DIRS": str(self.side)})
        return done.returncode, done.stdout, (self.side / "asked").read_text().splitlines()

    def ask(self, *words):
        code, said, _ = self.run_tool(*words)
        return json.loads(said) if said else code

    def test_about_a_text(self):
        one = self.home / "a b#1%.txt"
        one.write_text("héllo")
        found = self.ask("about", one.as_uri())
        self.assertEqual((found["name"], found["text"], found["kind"]), (one.name, "héllo", "text/plain"))

    def test_what_is_no_text_is_not_shown_as_text(self):
        (self.home / "x").write_bytes(b"\x7fELF\0\0\xff")
        self.assertEqual(self.ask("about", (self.home / "x").as_uri())["text"], "")
        os.mkfifo(self.home / "pipe")
        self.assertEqual(self.ask("about", (self.home / "pipe").as_uri())["text"], "")

    def test_gone_and_closed(self):
        self.assertEqual(self.ask("about", (self.home / "no").as_uri()), {"trouble": "gone"})
        shut = self.home / "shut"
        shut.mkdir(mode=0)
        self.addCleanup(shut.chmod, 0o700)
        if os.getuid():
            self.assertEqual(self.ask("about", shut.as_uri())["trouble"], "closed")
            self.assertEqual(self.ask("times", shut.as_uri()), {})
            self.assertEqual(self.ask("colour", shut.as_uri(), "red"), 1)

    def test_labels_keep_each_other_and_the_file(self):
        one = self.home / "a"
        one.write_text("same")
        if self.ask("tag", one.as_uri(), "on", "Red"):
            self.skipTest("this drive has no labels")
        self.ask("tag", one.as_uri(), "on", "Work")
        self.ask("tag", one.as_uri(), "on", "Red")
        self.assertEqual(self.ask("about", one.as_uri())["labels"], ["Work", "Red"])
        self.ask("tag", one.as_uri(), "off", "Work")
        self.ask("tag", one.as_uri(), "off", "Red")
        self.assertEqual((self.ask("about", one.as_uri())["labels"], one.read_text()), ([], "same"))

    def test_times_has_every_file(self):
        for name in "abc":
            (self.home / name).touch()
        self.assertEqual(sorted(self.ask("times", self.home.as_uri())), ["a", "b", "c"])

    def test_drives_leave_the_system_out(self):
        rows = [{"path": "/dev/sda", "children": [
                    {"path": "/dev/sda1", "fstype": "vfat", "mountpoints": ["/boot/efi"], "parttypename": "EFI System"},
                    {"path": "/dev/sda2", "fstype": "ext4", "mountpoints": ["/"], "size": 5},
                    {"path": "/dev/sda3", "fstype": "ntfs", "mountpoints": [None], "size": 2e11},
                    {"path": "/dev/sda4", "fstype": "ext4", "mountpoints": [None], "size": 3e6}]},
                {"path": "/dev/sdb", "rm": True, "children": [{"path": "/dev/sdb1", "fstype": "exfat", "label": "My stick", "mountpoints": ["/media/me/My stick"], "size": 8e9}]}]
        (self.side / "said-lsblk").write_text(json.dumps({"blockdevices": rows}))
        found = self.ask("places")["drives"]
        self.assertEqual([(one["name"], one["url"], one["removable"]) for one in found], [("My stick", "file:///media/me/My%20stick", True), ("200 GB", "", False), ("3 MB", "", False)])

    def test_recent_leaves_out_what_is_gone(self):
        (self.home / "new.pdf").touch()
        (self.home / "old é.txt").touch()
        rows = "".join(f'<bookmark href="{url}" visited="{when}"/>' for url, when in (
            ((self.home / "old é.txt").as_uri(), "2026-01-01T00:00:00Z"), ((self.home / "gone").as_uri(), "2027-01-03T00:00:00Z"),
            ("https://example.org/x", "2027-01-04T00:00:00Z"), ((self.home / "new.pdf").as_uri(), "2027-01-02T00:00:00Z")))
        (self.side / "recently-used.xbel").write_text(f'<?xml version="1.0"?><xbel version="1.0">{rows}</xbel>')
        # The test itself may run below /tmp, which is left out.
        if not str(self.home).startswith("/tmp/"):
            self.assertEqual([(one["name"], one["icon"]) for one in self.ask("recent")], [("new.pdf", "application-pdf"), ("old é.txt", "text-plain")])
        (self.side / "recently-used.xbel").write_text("<broken")
        self.assertEqual(self.ask("recent"), [])

    def test_kinds(self):
        for name, kind in (("a.tar.gz", "application/x-compressed-tar"), ("b.GZ", "application/gzip"), ("c.c", "text/x-csrc"), ("none", ""), (".txt", "text/plain")):
            (self.home / name).touch()
            self.assertEqual(self.ask("about", (self.home / name).as_uri())["kind"], kind, name)

    def test_the_folders_of_the_user(self):
        for name in ("Music", "my é docs"):
            (self.side / name).mkdir()
        (self.side / "user-dirs.dirs").write_text('# mine\nXDG_MUSIC_DIR="$HOME/Music"\nXDG_DOCUMENTS_DIR="$HOME/my é docs"\nXDG_VIDEOS_DIR="$HOME/gone"\nXDG_PICTURES_DIR="$HOME/"\n')
        self.assertEqual([(one["name"], one["kind"]) for one in self.ask("places")["folders"]], [("Home", "home"), ("my é docs", "documents"), ("Music", "music")])

    def test_colours_and_drives_are_left_to_the_system(self):
        one = self.home / "folder"
        one.mkdir()
        os.utime(one, (1, 1))
        code, _, asked = self.run_tool("colour", one.as_uri(), "red")
        self.assertEqual((code, asked), (0, [f"kwriteconfig6 --file {one}/.directory --group Desktop Entry --key Icon folder-red"]))
        self.assertGreater(one.stat().st_mtime, 1)
        (one / ".directory").write_text("[Desktop Entry]\nIcon=folder-red\n")
        self.assertEqual(self.ask("about", one.as_uri())["colour"], "red")
        (self.side / "said-lsblk").write_text("sdb\n")
        self.assertEqual(self.run_tool("eject", "/dev/sdb1")[2][::2], ["udisksctl unmount --block-device /dev/sdb1", "udisksctl power-off --block-device /dev/sdb"])

    def test_odd_words_are_refused(self):
        for words in ([], ["about", "http://x/y"], ["about", "file://other/y"], ["about", "file:///a%00b"], ["mount", "/etc/passwd"], ["eject", "/dev/../etc"], ["tag", "file:///x", "on", "a,b"], ["colour", "file:///x", "../y"]):
            self.assertEqual(self.run_tool(*words), (2, "", []), words)


if __name__ == "__main__":
    unittest.main(buffer=True)
