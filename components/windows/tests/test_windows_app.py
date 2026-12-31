#!/usr/bin/env python3
"""Opening .exe files: the right files, one folder per program, and closed off on request."""
import importlib.machinery
import importlib.util
import json
import os
import re
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

sys.dont_write_bytecode = True  # no cache files in the image folder
TOOL = Path(__file__).resolve().parent.parent / "files/usr/lib/wisos/windows-app"
LIST = TOOL.parent.parent.parent / "share/wisos/windows/alternatives.json"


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
        # Tests must not start services of the PC they run on.
        keep = mock.patch.object(self.app, "keep_earlier_versions")
        self.pictures = keep.start()
        self.addCleanup(keep.stop)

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

    def link(self, prefix, name, target, words=""):
        """A shortcut as Windows installers write them."""
        import struct
        path = target.encode("cp1252") + b"\0"
        info = struct.pack("<7I", 28 + len(path), 28, 1, 0, 28, 0, 28 + len(path) - 1) + path
        flags = 2 | 128 | (32 if words else 0)
        data = struct.pack("<I16sI", 76, bytes(16), flags).ljust(76, b"\0") + info
        if words:
            data += struct.pack("<H", len(words)) + words.encode("utf-16-le")
        file = prefix / "drive_c/ProgramData/Microsoft/Windows/Start Menu/Programs" / f"{name}.lnk"
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_bytes(data)
        return file

    def test_installed_programs_appear_and_disappear(self):
        prefix = self.app.BASE / "programs/tool-12345678"
        program = prefix / "drive_c/Program Files/Tool $1/Tool.exe"
        program.parent.mkdir(parents=True)
        program.write_bytes(b"MZ")
        (program.parent / "unins000.exe").write_bytes(b"MZ")
        self.link(prefix, "My Tool", "C:\\program files\\tool $1\\TOOL.EXE", "--open now")
        self.link(prefix, "Uninstall My Tool", "C:\\Program Files\\Tool $1\\unins000.exe")
        self.link(prefix, "Elsewhere", "C:\\..\\..\\secret.exe")
        self.assertEqual(self.app.menu(), ["wisos-windows-tool-12345678-my-tool"])
        entry = self.app.MENU / "wisos-windows-tool-12345678-my-tool.desktop"
        text = entry.read_text()
        self.assertIn("Name=My Tool\n", text)
        self.assertIn("StartupWMClass=tool.exe\n", text)
        self.assertIn('Tool \\\\$1/Tool.exe" "--open" "now"\n', text)
        program.unlink()
        self.assertEqual(self.app.menu(), [])
        self.assertFalse(entry.exists())

    def test_a_broken_shortcut_is_skipped(self):
        file = self.link(self.app.BASE / "programs/x", "x", "C:\\x.exe")
        for size in range(0, len(file.read_bytes()), 7):
            short = self.file("short.lnk", b"")
            short.write_bytes(file.read_bytes()[:size])
            self.app.shortcut(short)

    def test_nothing_opens_without_a_yes(self):
        with mock.patch.object(self.app, "screen", return_value=False), mock.patch.object(self.app, "open_program") as opened:
            self.app.click(self.file("Downloads/tool.exe"), [], True)
            opened.assert_not_called()

    def test_the_users_choice_is_kept(self):
        file = self.file("Downloads/tool.exe")
        self.app.remember(file, "windows")
        with mock.patch.object(self.app, "in_windows", return_value=0) as windows, mock.patch.object(self.app, "open_program") as proton:
            self.app.click(file, [], True)
            windows.assert_called_once_with(file)
            proton.assert_not_called()
        self.app.remember(file, "ask")
        self.assertEqual(self.app.choices(), {})

    def test_a_program_that_fails_in_proton_can_move_to_windows(self):
        file = self.file("Downloads/tool.exe")
        self.app.READY.parent.mkdir(parents=True, exist_ok=True)
        self.app.READY.write_text(self.app.VERSION)
        for yes, way in ((False, {}), (True, {str(file): "windows"})):
            with mock.patch.object(self.app, "in_windows") as windows, mock.patch.object(self.app, "open_program", return_value=1), \
                    mock.patch.object(self.app, "screen", side_effect=[True, yes]):
                self.app.click(file, [], True)
                self.assertEqual(windows.called, yes)
            self.assertEqual(self.app.choices(), way)
        self.assertTrue(self.pictures.called)  # the user's files can be brought back

    def named(self, name, maker_says=""):
        """A program with the name its maker gave it, as Windows stores it."""
        label = f"ProductName\0\0{maker_says}\0".encode("utf-16-le") if maker_says else b""
        return self.file(f"Downloads/{name}", b"MZ" + bytes(30) + label)

    def test_the_right_wisos_version_is_found(self):
        self.app.ALTERNATIVES = LIST
        for name, maker_says, title in (
                ("setup.exe", "Adobe Photoshop 2026", "GIMP"), ("SteamSetup.exe", "Steam", "Steam"), ("npp.8.7.Installer.x64.exe", "", "Notepad Next"),
                ("Notepad++.exe", "Notepad++", "Notepad Next"), ("7z2409-x64.exe", "7-Zip", "Ark"), ("x.exe", "qBittorrent", "qBittorrent"),
                ("OfficeSetup.exe", "Microsoft Office", "LibreOffice"), ("outlook.exe", "Microsoft Outlook", "Thunderbird"),
                ("ZoomInstallerFull.exe", "Zoom", "Zoom"), ("vlc-3.0.21-win64.exe", "", "VLC"), ("DiscordSetup.exe", "", "Discord")):
            found = self.app.alternative(self.named(name, maker_says))
            self.assertEqual(found and found["title"], title, name)
        for name, maker_says in (("tool.exe", ""), ("unzoomed.exe", "Unzoomed"), ("tool.exe", "Steamroller"), ("notepad.exe", "Notepad")):
            self.assertIsNone(self.app.alternative(self.named(name, maker_says)), name + maker_says)

    def test_the_list_is_sound(self):
        known = json.loads(LIST.read_text())
        names = [name for one in known for name in one["names"]]
        self.assertEqual(len(names), len(set(names)))
        for one in known:
            self.assertRegex(one["app"], r"^[A-Za-z0-9_]+(\.[A-Za-z0-9_-]+){2,}$")
        for name in names:
            self.assertEqual(name, " ".join(re.findall(r"[a-z]+\+*|[0-9]+", name)), "this name can never be found")

    def test_a_program_that_fails_is_replaced_only_with_a_yes(self):
        self.app.ALTERNATIVES = LIST
        file = self.named("setup.exe", "Adobe Photoshop")
        self.app.READY.parent.mkdir(parents=True, exist_ok=True)
        self.app.READY.write_text(self.app.VERSION)
        for yes in (True, False):
            ran = []
            done = lambda words, **more: ran.append(words) or mock.Mock(returncode=1 if words[1] == "info" else 0)
            with mock.patch.object(self.app, "open_program", return_value=1), mock.patch.object(self.app, "in_windows") as windows, \
                    mock.patch.object(self.app, "screen", side_effect=[True, yes, False]), \
                    mock.patch.object(self.app.subprocess, "run", side_effect=done), mock.patch.object(self.app.subprocess, "Popen") as started:
                self.app.click(file, [], True)
            self.assertEqual(["wis", "install", "org.gimp.GIMP", "--from", "flathub", "--yes"] in ran, yes)
            self.assertEqual(any(call.args[0] == ["flatpak", "run", "org.gimp.GIMP"] for call in started.call_args_list), yes)
            windows.assert_not_called()

    def test_a_program_that_works_is_never_replaced(self):
        self.app.READY.parent.mkdir(parents=True, exist_ok=True)
        self.app.READY.write_text(self.app.VERSION)
        with mock.patch.object(self.app, "open_program", return_value=0), mock.patch.object(self.app, "screen", return_value=True), \
                mock.patch.object(self.app, "offer") as offer:
            self.app.click(self.named("SteamSetup.exe", "Steam"), [], True)
            offer.assert_not_called()

    def test_a_pc_that_cannot_run_windows_is_not_asked_to_set_it_up(self):
        self.app.ALTERNATIVES = LIST
        with mock.patch.object(self.app, "windows_ready", return_value=False), mock.patch.object(self.app, "screen") as asked, \
                mock.patch.object(self.app, "windows_blocked", return_value="needs 7 GB memory"), mock.patch.object(self.app, "offer") as offer:
            self.assertEqual(self.app.in_windows(self.named("OfficeSetup.exe", "Microsoft Office")), 0)
            self.assertIn("7 GB", offer.call_args.args[1])
            with self.assertRaises(self.app.Problem):
                self.app.in_windows(self.named("tool.exe"))
            asked.assert_not_called()

    def test_what_comes_with_wisos_is_not_downloaded(self):
        with mock.patch.object(self.app, "screen", return_value=True), mock.patch.object(self.app.shutil, "which", return_value="/usr/bin/ark"), \
                mock.patch.object(self.app.subprocess, "run") as ran, mock.patch.object(self.app.subprocess, "Popen") as started:
            self.app.offer({"app": "org.kde.ark", "command": "ark", "title": "Ark", "same": False}, "It did not open.")
        ran.assert_not_called()
        self.assertEqual(started.call_args.args[0], ["ark"])

    def test_no_internet_says_so(self):
        failed = mock.Mock(returncode=1)
        with mock.patch.object(self.app, "screen", return_value=True), mock.patch.object(self.app.subprocess, "run", return_value=failed), \
                mock.patch.object(self.app.subprocess, "Popen") as started, self.assertRaisesRegex(self.app.Problem, "internet"):
            self.app.offer({"app": "org.gimp.GIMP", "title": "GIMP", "same": False}, "It did not open.")
        self.assertEqual(started.call_count, 1)  # the message only, not the program

    def test_office_goes_straight_to_windows(self):
        file = self.file("Downloads/OfficeSetup.exe", b"MZ" + "Microsoft Office Click-to-Run".encode("utf-16-le"))
        self.assertIn("Microsoft 365", self.app.needs_windows(file))
        self.assertEqual(self.app.needs_windows(self.file("Downloads/tool.exe")), "")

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


    def test_removing_a_program_keeps_the_users_files(self):
        letter = self.file("Documents/letter.txt")
        programs = self.app.BASE / "programs"
        for name in ("tool-12345678", "tool-2-87654321"):
            (programs / name / "drive_c/users/me").mkdir(parents=True)
            (programs / name / "dosdevices").mkdir()
            (programs / name / "drive_c/users/me/Documents").symlink_to(letter.parent)
            (programs / name / "dosdevices/z:").symlink_to("/")
        self.app.remove("wisos-windows-tool-12345678-tool")
        self.assertEqual([one.name for one in programs.iterdir()], ["tool-2-87654321"])
        self.assertTrue(letter.exists())
        for wrong in ("wisos-windows-tool-12345678-tool", "wisos-windows-", "../x"):
            with self.assertRaises(self.app.Problem):
                self.app.remove(wrong)

if __name__ == "__main__":
    unittest.main()
