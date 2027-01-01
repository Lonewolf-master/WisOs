#!/usr/bin/env python3
"""How other programs reach our Files: "show in folder", and choosing a file (the portal).
Both are written in C++ for Qt, so this needs the compiled ones. The loading test (load.sh)
has them; where they are missing, this test says so and is skipped."""
import json
import os
import shutil
import subprocess
import tempfile
import time
import unittest
from pathlib import Path

TOOLS = [Path("/usr/bin/wisos-folders"), Path("/usr/bin/wisos-chooser")]
READY = all(one.is_file() and one.read_bytes()[:4] == b"\x7fELF" for one in TOOLS) and shutil.which("dbus-daemon") and shutil.which("busctl")
PORTAL = ("org.freedesktop.impl.portal.desktop.wisos", "/org/freedesktop/portal/desktop", "org.freedesktop.impl.portal.FileChooser")
FOLDERS = ("org.freedesktop.FileManager1", "/org/freedesktop/FileManager1", "org.freedesktop.FileManager1")


@unittest.skipUnless(READY, "the compiled programs are not here")
class Ways(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.box = Path(folder.name)
        bus = subprocess.Popen(["dbus-daemon", "--session", "--nofork", "--print-address=1"], stdout=subprocess.PIPE, text=True)
        self.addCleanup(self.end, bus)
        self.env = {**os.environ, "PATH": f"{self.box}:{os.environ['PATH']}", "BOX": str(self.box), "WISOS_KDIALOG": str(self.box / "kdialog"), "HOME": str(self.box),
                    "DBUS_SESSION_BUS_ADDRESS": bus.stdout.readline().strip(), "LC_ALL": "C.UTF-8"}
        self.tool("wisos-files", 'printf "%s\\n" "$*" >>"$BOX/files"')
        for one in TOOLS:
            self.addCleanup(self.end, subprocess.Popen([one], env=self.env))
        for name in (PORTAL[0], FOLDERS[0]):
            for _ in range(50):
                if subprocess.run(["busctl", "--user", "status", name], env=self.env, capture_output=True, check=False).returncode == 0:
                    break
                time.sleep(0.1)

    @staticmethod
    def end(program):
        program.terminate()
        program.wait(5)
        if program.stdout:
            program.stdout.close()

    def tool(self, name, words):
        (self.box / name).write_text(f"#!/bin/bash\n{words}\n")
        (self.box / name).chmod(0o755)

    def call(self, *words):
        done = subprocess.run(["busctl", "--user", "--json=short", "call", *words], env=self.env, capture_output=True, text=True, timeout=20, check=False)
        self.assertEqual(done.returncode, 0, done.stderr)
        return json.loads(done.stdout)["data"] if done.stdout.strip() else None

    def ask(self, method, title, *options):
        code, results = self.call(*PORTAL, method, "osssa{sv}", "/org/freedesktop/portal/desktop/request/1", "app", "", title, *options)
        return code, results.get("uris", {}).get("data")

    def heard(self):
        return (self.box / "heard").read_text().splitlines()

    def test_show_in_folder(self):
        self.call(*FOLDERS, "ShowItems", "ass", "2", "file:///tmp/a%20b.txt", "not an address", "")
        self.call(*FOLDERS, "ShowFolders", "ass", "1", "file:///tmp", "")
        for _ in range(50):
            if (self.box / "files").exists() and len((self.box / "files").read_text().splitlines()) == 2:
                break
            time.sleep(0.1)
        self.assertEqual(sorted((self.box / "files").read_text().splitlines()), ["--show file:///tmp/a%20b.txt", "file:///tmp"])

    def test_open_several_with_rules(self):
        self.tool("kdialog", 'printf "%s\\n" "$@" >"$BOX/heard"; printf "/tmp/a b#1.png\\n/tmp/c.png\\n"')
        code, found = self.ask("OpenFile", "Choose pictures", "3", "multiple", "b", "true", "current_folder", "ay", "5", "47", "116", "109", "112", "0",
                               "filters", "a(sa(us))", "1", "Pictures", "2", "0", "*.png", "1", "image/jpeg")
        self.assertEqual((code, found), (0, ["file:///tmp/a%20b%231.png", "file:///tmp/c.png"]))
        self.assertEqual(self.heard(), ["--title=Choose pictures", "--separate-output", "--multiple", "--getopenfilename", "/tmp", "*.png image/jpeg"])

    def test_save_keeps_to_the_name(self):
        self.tool("kdialog", 'printf "%s\\n" "$@" >"$BOX/heard"; echo /tmp/x.txt')
        self.assertEqual(self.ask("SaveFile", "", "1", "current_name", "s", "../../etc/x.txt"), (0, ["file:///tmp/x.txt"]))
        self.assertEqual(self.heard(), ["--getsavefilename", f"{self.box}/x.txt"])

    def test_cancel_and_a_window_that_cannot_start(self):
        self.tool("kdialog", "exit 1")
        self.assertEqual(self.ask("OpenFile", "x", "0"), (1, None))
        (self.box / "kdialog").unlink()
        self.assertEqual(self.ask("OpenFile", "x", "0"), (2, None))

    def test_several_files_into_one_folder_never_replace(self):
        (self.box / "a.txt").write_text("mine")
        self.tool("kdialog", f"echo {self.box}")
        code, found = self.ask("SaveFiles", "x", "1", "files", "aay", "2", "6", "97", "46", "116", "120", "116", "0", "2", "98", "0")
        self.assertEqual((code, found), (0, [f"file://{self.box}/a%20(1).txt", f"file://{self.box}/b"]))

    def test_the_window_goes_with_the_program(self):
        self.tool("kdialog", 'echo $$ >"$BOX/window"; exec sleep 60')
        asking = subprocess.Popen(["busctl", "--user", "--json=short", "call", *PORTAL, "OpenFile", "osssa{sv}", "/org/freedesktop/portal/desktop/request/7", "a", "", "x", "0"],
                                  env=self.env, stdout=subprocess.PIPE, text=True)
        for _ in range(50):
            if (self.box / "window").exists():
                break
            time.sleep(0.1)
        self.call(PORTAL[0], "/org/freedesktop/portal/desktop/request/7", "org.freedesktop.impl.portal.Request", "Close")
        self.assertEqual(json.loads(asking.communicate(timeout=10)[0])["data"][0], 2)


if __name__ == "__main__":
    unittest.main()
