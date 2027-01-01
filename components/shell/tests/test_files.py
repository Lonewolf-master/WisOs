#!/usr/bin/env python3
"""What Files asks besides the folder itself, with real files in a folder of its own."""
import contextlib
import importlib.machinery
import importlib.util
import io
import json
import os
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

sys.dont_write_bytecode = True
PATH = Path(__file__).resolve().parents[1] / "files/usr/lib/wisos/shell-files"
loader = importlib.machinery.SourceFileLoader("files", str(PATH))
files = importlib.util.module_from_spec(importlib.util.spec_from_loader("files", loader))
loader.exec_module(files)


def ask(*words):
    with contextlib.redirect_stdout(io.StringIO()) as said:
        code = files.main(list(words))
    return json.loads(said.getvalue()) if said.getvalue() else code


class Files(unittest.TestCase):
    def setUp(self):
        # Not in /tmp, which on some PCs has no labels.
        tmp = tempfile.TemporaryDirectory(dir=Path(__file__).parent)
        self.addCleanup(tmp.cleanup)
        self.home = Path(tmp.name)

    def test_about_a_text(self):
        one = self.home / "a b#1%.txt"
        one.write_text("héllo")
        found = ask("about", one.as_uri())
        self.assertEqual((found["name"], found["text"], found["kind"]), (one.name, "héllo", "text/plain"))

    def test_what_is_no_text_is_not_shown_as_text(self):
        (self.home / "x").write_bytes(b"\x7fELF\0\0\xff")
        self.assertEqual(ask("about", (self.home / "x").as_uri())["text"], "")
        os.mkfifo(self.home / "pipe")
        self.assertEqual(ask("about", (self.home / "pipe").as_uri())["text"], "")

    def test_gone_and_closed(self):
        self.assertEqual(ask("about", (self.home / "no").as_uri()), {"trouble": "gone"})
        shut = self.home / "shut"
        shut.mkdir(mode=0)
        self.addCleanup(shut.chmod, 0o700)
        if os.getuid():
            self.assertEqual(ask("about", shut.as_uri())["trouble"], "closed")
            self.assertEqual(ask("times", shut.as_uri()), {})
            self.assertEqual(ask("colour", shut.as_uri(), "red"), 1)

    def test_labels_keep_each_other_and_the_file(self):
        one = self.home / "a"
        one.write_text("same")
        if ask("tag", one.as_uri(), "on", "Red"):
            self.skipTest("this drive has no labels")
        ask("tag", one.as_uri(), "on", "Work")
        ask("tag", one.as_uri(), "on", "Red")
        self.assertEqual(ask("about", one.as_uri())["labels"], ["Work", "Red"])
        ask("tag", one.as_uri(), "off", "Work")
        ask("tag", one.as_uri(), "off", "Red")
        self.assertEqual((files.labels(one), one.read_text()), ([], "same"))

    def test_times_has_every_file(self):
        for name in "abc":
            (self.home / name).touch()
        self.assertEqual(sorted(ask("times", self.home.as_uri())), ["a", "b", "c"])

    def test_drives_leave_the_system_out(self):
        rows = [{"path": "/dev/sda", "children": [
                    {"path": "/dev/sda1", "fstype": "vfat", "mountpoints": ["/boot/efi"], "parttypename": "EFI System"},
                    {"path": "/dev/sda2", "fstype": "ext4", "mountpoints": ["/"], "size": 5},
                    {"path": "/dev/sda3", "fstype": "ntfs", "mountpoints": [None], "size": 2e11}]},
                {"path": "/dev/sdb", "rm": True, "children": [{"path": "/dev/sdb1", "fstype": "exfat", "label": "My stick", "mountpoints": ["/media/me/My stick"], "size": 8e9}]}]
        with mock.patch.object(files, "run", lambda *_, **__: (True, json.dumps({"blockdevices": rows}))):
            found = files.drives()
        self.assertEqual([(one["name"], one["url"], one["removable"]) for one in found], [("My stick", "file:///media/me/My%20stick", True), ("200 GB", "", False)])

    def test_recent_leaves_out_what_is_gone(self):
        (self.home / "new.pdf").touch()
        (self.home / "old é.txt").touch()
        rows = "".join(f'<bookmark href="{url}" visited="{when}"/>' for url, when in (
            ((self.home / "old é.txt").as_uri(), "2026-01-01T00:00:00Z"), ((self.home / "gone").as_uri(), "2027-01-03T00:00:00Z"),
            ("https://example.org/x", "2027-01-04T00:00:00Z"), ((self.home / "new.pdf").as_uri(), "2027-01-02T00:00:00Z")))
        (self.home / "recently-used.xbel").write_text(f'<?xml version="1.0"?><xbel version="1.0">{rows}</xbel>')
        with mock.patch.dict(os.environ, {"XDG_DATA_HOME": str(self.home)}):
            self.assertEqual([(one["name"], one["icon"]) for one in ask("recent")], [("new.pdf", "application-pdf"), ("old é.txt", "text-plain")])
            (self.home / "recently-used.xbel").write_text("<broken")
            self.assertEqual(ask("recent"), [])

    def test_odd_words_are_refused(self):
        with mock.patch.object(files, "run", side_effect=AssertionError):
            for words in ([], ["about", "http://x/y"], ["about", "file://other/y"], ["mount", "/etc/passwd"], ["eject", "/dev/../etc"], ["tag", "file:///x", "on", "a,b"], ["colour", "file:///x", "../y"]):
                self.assertEqual(files.main(words), 2, words)


if __name__ == "__main__":
    unittest.main(buffer=True)
