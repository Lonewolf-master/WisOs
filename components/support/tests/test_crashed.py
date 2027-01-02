#!/usr/bin/env python3
"""The message after a crash: plain words, no helpers, not twice."""
import json
import os
import socket
import subprocess
import tempfile
import unittest
from pathlib import Path

TOOL = Path(__file__).resolve().parents[1] / "files/usr/lib/wisos/crashed"


class Crashed(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.home = Path(tmp.name)
        programs, tools = self.home / "data/applications", self.home / "bin"
        programs.mkdir(parents=True)
        tools.mkdir()
        (programs / "org.kde.kate.desktop").write_text("[Desktop Entry]\nName=Text\nExec=kate -b %U\n[Desktop Action new]\nName=New\n")
        (programs / "helper.desktop").write_text("[Desktop Entry]\nName=Helper\nExec=helper\nNoDisplay=true\n")
        for name, answer in (("notify-send", "echo open"), ("kstart", ":")):
            (tools / name).write_text(f'#!/bin/sh\necho "{name} $*" >>{self.home}/log\n{answer}\n')
            (tools / name).chmod(0o755)

    def crash(self, **about):
        here, there = socket.socketpair(socket.AF_UNIX, socket.SOCK_SEQPACKET)
        data = json.dumps(about).encode()
        for start in range(0, len(data), 20):  # it arrives in pieces
            here.send(data[start:start + 20])
        here.close()
        env = {"HOME": str(self.home), "XDG_RUNTIME_DIR": str(self.home), "XDG_DATA_HOME": str(self.home / "data"),
               "XDG_DATA_DIRS": "/nowhere", "PATH": f"{self.home}/bin:{os.environ['PATH']}"}
        command = ["sh", "-c", f'exec 3<&0 0</dev/null; exec python3 "{TOOL}"']
        done = subprocess.run(command, stdin=there, env=env, capture_output=True, text=True, timeout=20)
        there.close()
        self.assertEqual(done.returncode, 0, done.stderr)
        log = self.home / "log"
        return log.read_text() if log.exists() else ""

    def test_a_program_by_its_plain_name_and_open_again(self):
        text = self.crash(COREDUMP_EXE="/usr/bin/kate", COREDUMP_PID="12")
        self.assertIn("Text stopped by itself", text)
        self.assertIn("kstart --application org.kde.kate", text)
        self.assertNotIn("KDE ", text)

    def test_found_by_its_unit(self):
        self.assertIn("Text stopped", self.crash(COREDUMP_EXE="/usr/bin/other", COREDUMP_USER_UNIT="app-org.kde.kate@77.service"))

    def test_not_twice_in_a_minute(self):
        self.crash(COREDUMP_EXE="/usr/bin/kate")
        self.assertEqual(self.crash(COREDUMP_EXE="/usr/bin/kate").count("stopped by itself"), 1)

    def test_helpers_are_quiet(self):
        self.assertEqual(self.crash(COREDUMP_EXE="/usr/bin/helper") + self.crash(COREDUMP_EXE="/usr/libexec/unknown"), "")

    def test_our_programs_are_not_the_desktop(self):
        (self.home / "data/applications/wisos-files.desktop").write_text("[Desktop Entry]\nName=Wis Files\nExec=wisos-files %u\n")
        ours = "/usr/bin/quickshell -p /usr/share/wisos/shell/"
        text = self.crash(COREDUMP_EXE="/usr/bin/quickshell", COREDUMP_CMDLINE=ours + "files.qml")
        self.assertIn("Wis Files stopped by itself", text)
        self.assertIn("kstart --application wisos-files", text)
        self.assertNotIn("The desktop", text)
        # A question has no name; the program that asked shows it again in another way.
        self.assertEqual(self.crash(COREDUMP_EXE="/usr/bin/quickshell", COREDUMP_CMDLINE=ours + "ask.qml"), text)

    def test_a_hidden_program_with_windows(self):
        (self.home / "data/applications/org.kde.dolphin.desktop").write_text("[Desktop Entry]\nNoDisplay=true\nX-WisOs-Named=true\nName=Dolphin\nExec=dolphin %u\n")
        text = self.crash(COREDUMP_EXE="/usr/bin/dolphin")
        self.assertIn("A program stopped by itself", text)
        self.assertNotIn("Dolphin", text)

    def test_old_notes_go(self):
        notes = self.home / ".cache/kcrash-metadata"
        notes.mkdir(parents=True)
        (notes / "kate.boot.12.ini").touch()
        (notes / "kate.boot.13.ini").touch()
        self.crash(COREDUMP_EXE="/usr/bin/kate", COREDUMP_PID="12")
        self.assertEqual([one.name for one in notes.iterdir()], ["kate.boot.13.ini"])



class SecondLook(unittest.TestCase):
    def test_a_missed_crash_is_looked_for_again(self):
        """KDE's service can miss the entry in the log. It must start again soon, and not for ever."""
        folder = Path(__file__).resolve().parents[1] / "files/etc/systemd/system/drkonqi-coredump-processor@.service.d"
        lines = (folder / "wisos.conf").read_text().splitlines()
        value = dict(line.split("=", 1) for line in lines if "=" in line and not line.startswith("#"))
        self.assertEqual(value["Restart"], "on-failure")
        self.assertLessEqual(int(value["RuntimeMaxSec"]), 12)  # the start test waits 25 seconds
        rounds = int(value["RuntimeMaxSec"]) + int(value["RestartSec"])
        self.assertLess(int(value["StartLimitBurst"]) * rounds, 600)  # so that the limit is reached

if __name__ == "__main__":
    unittest.main()
