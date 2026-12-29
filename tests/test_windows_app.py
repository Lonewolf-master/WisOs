#!/usr/bin/env python3
"""Opening .exe files: the right files, one folder per program, and closed off on request."""
import importlib.machinery
import importlib.util
import os
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

sys.dont_write_bytecode = True  # no cache files in the image folder
TOOL = Path(__file__).resolve().parent.parent / "os/config/includes.chroot/usr/lib/wistos/windows-app"


class WindowsApp(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.home = Path(folder.name).resolve()
        change = mock.patch.dict(os.environ, {"HOME": str(self.home), "XDG_DATA_HOME": "", "XDG_RUNTIME_DIR": "/run/user/7",
                                              "DBUS_SESSION_BUS_ADDRESS": "unix:path=/x", "WAYLAND_DISPLAY": "wayland-0"})
        change.start()
        self.addCleanup(change.stop)
        loader = importlib.machinery.SourceFileLoader("windows_app", str(TOOL))
        self.app = importlib.util.module_from_spec(importlib.util.spec_from_loader(loader.name, loader))
        loader.exec_module(self.app)

    def file(self, name, start=b"MZ"):
        file = self.home / name
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_bytes(start + bytes(20))
        return file

    def shown(self, file):
        words = self.app.closed_off(file, self.app.own_folder(file))
        return [(words[i], words[i + 1]) for i, word in enumerate(words) if word in ("--bind", "--ro-bind", "--ro-bind-try")]

    def test_the_content_decides_and_not_the_name(self):
        self.assertEqual(self.app.kind(self.file("a.txt")), "exe")
        self.assertEqual(self.app.kind(self.file("a.msi", bytes.fromhex("d0cf11e0a1b11ae1"))), "msi")
        for bad in (self.file("page.exe", b"<html>"), self.home / "missing.exe"):
            with self.assertRaises(self.app.Problem):
                self.app.kind(bad)

    def test_each_program_has_its_own_folder(self):
        one, two = self.app.own_folder(self.file("a/setup.exe")), self.app.own_folder(self.file("b/setup.exe"))
        self.assertNotEqual(one, two)
        self.assertRegex(self.app.own_folder(Path("/x/../é $(rm).exe")).name, r"^[a-z0-9-]+$")

    def test_one_storage(self):
        prefix = self.home / "prefix"
        (prefix / "drive_c/users/steamuser/Documents/My Games").mkdir(parents=True)
        (self.home / "Documents").mkdir()
        (self.home / "Documents/letter.txt").write_text("mine")
        with mock.patch.object(self.app, "personal", lambda _word, usual: self.home / usual):
            self.app.one_storage(prefix)
            self.app.one_storage(prefix)  # a second time changes nothing
        self.assertEqual((prefix / "drive_c/users/steamuser/Documents/letter.txt").read_text(), "mine")
        self.app.shutil.rmtree(prefix)  # as "reset" does
        self.assertEqual((self.home / "Documents/letter.txt").read_text(), "mine")

    def test_a_download_sees_only_itself(self):
        file = self.file("Downloads/tool.exe")
        shown = self.shown(file)
        self.assertIn(("--ro-bind", str(file)), shown)
        for private in (self.home, self.home / "Downloads", self.home / ".ssh"):
            self.assertNotIn(str(private), [place for _, place in shown])

    def test_a_program_in_its_own_folder_may_use_that_folder(self):
        self.assertIn(("--bind", str(self.home / "Games/one")), self.shown(self.file("Games/one/one.exe")))

    def test_the_way_to_the_session_is_closed(self):
        file = self.file("Downloads/tool.exe")
        self.assertNotIn("DBUS_SESSION_BUS_ADDRESS", self.app.settings(file))
        self.assertNotIn("/run/user/7/bus", " ".join(self.app.closed_off(file, self.home)))

    def test_shared_parts_cannot_be_changed(self):
        file = self.file("Downloads/tool.exe")
        self.assertIn(("--ro-bind", str(self.app.PROTON)), self.shown(file))
        self.assertNotIn(("--bind", str(self.app.RUNTIME)), self.shown(file))
        words = self.app.closed_off(file, self.home)
        self.assertEqual(words[words.index("--tmp-overlay") + 1], str(self.app.RUNTIME))


if __name__ == "__main__":
    unittest.main()
