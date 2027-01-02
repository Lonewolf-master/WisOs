#!/usr/bin/env python3
"""Runs the service for copied texts on a bus of its own, with stand-ins for the clipboard.
It is written in C++ for Qt, so this needs the compiled one: WISOS_CLIPBOARD=/path. The
loading test (load.sh) has it; where it is missing, this test says so and is skipped."""
import json
import os
import shutil
import signal
import subprocess
import tempfile
import time
import unittest
from pathlib import Path

TOOL = os.environ.get("WISOS_CLIPBOARD", "/usr/bin/wisos-clipboard")
READY = os.access(TOOL, os.X_OK) and shutil.which("dbus-daemon") and b"\x7fELF" == Path(TOOL).read_bytes()[:4]
STAND_INS = {
    "wl-copy": 'if [ "$1" = --clear ]; then : >"$BOX/board"; else cat >"$BOX/board"; echo . >>"$BOX/offers"; fi',
    "wl-paste": 'if [ "$1" = --list-types ]; then cat "$BOX/types"; else echo . >>"$BOX/watches"; exec sleep 60; fi',
    "kreadconfig6": 'cat "$BOX/keep"',
}


@unittest.skipUnless(READY, "the compiled wisos-clipboard is not here")
class Clipboard(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.box = Path(folder.name)
        for name, words in STAND_INS.items():
            (self.box / name).write_text(f"#!/bin/sh\n{words}\n")
            (self.box / name).chmod(0o755)
        for name, words in {"board": "", "types": "text/plain\n", "keep": "false\n"}.items():
            (self.box / name).write_text(words)
        self.file = self.box / "data/wisos/clipboard.json"
        bus = subprocess.Popen(["dbus-daemon", "--session", "--nofork", "--print-address=1"], stdout=subprocess.PIPE, text=True)
        self.addCleanup(self.end, bus)
        self.env = {**os.environ, "BOX": str(self.box), "PATH": f"{self.box}:{os.environ['PATH']}", "XDG_DATA_HOME": str(self.box / "data"),
                    "DBUS_SESSION_BUS_ADDRESS": bus.stdout.readline().strip(), "LC_ALL": "C.UTF-8"}
        self.begin()

    @staticmethod
    def end(program):
        program.terminate()
        program.wait(5)
        if program.stdout:
            program.stdout.close()

    def begin(self):
        self.service = subprocess.Popen([TOOL, "serve"], env=self.env, stderr=subprocess.DEVNULL, start_new_session=True)
        self.addCleanup(self.stop)
        for _ in range(50):
            if self.ask("list").returncode == 0:
                return
            time.sleep(0.1)
        self.fail("the service does not answer")

    def stop(self):
        if self.service.poll() is None:
            os.killpg(self.service.pid, signal.SIGTERM)
            self.service.wait(5)

    def ask(self, *words, heard=b"", state="data"):
        return subprocess.run([TOOL, *words], input=heard, env={**self.env, "CLIPBOARD_STATE": state}, capture_output=True, timeout=15)

    def copy(self, text, state="data"):
        self.assertEqual(self.ask("tell", heard=text if isinstance(text, bytes) else text.encode(), state=state).returncode, 0)

    def texts(self):
        return json.loads(self.ask("list").stdout)

    def board(self):
        return (self.box / "board").read_text()

    def last(self):
        said = subprocess.run(["busctl", f"--address={self.env['DBUS_SESSION_BUS_ADDRESS']}", "call", "org.kde.klipper", "/klipper", "org.kde.klipper.klipper", "getClipboardContents"],
                              capture_output=True, text=True, timeout=10)
        return said.stdout.strip()

    def test_newest_first_and_each_text_once(self):
        for text in ("one", "zwei ü 🌊\n\"x\"", "one", "  ", b"a\0b"):
            self.copy(text)
        self.assertEqual(self.texts(), ["ab", "one", "zwei ü 🌊\n\"x\""])

    def test_it_does_not_grow_without_end(self):
        for i in range(33):
            self.copy(str(i))
        self.copy("x" * 200_001)
        self.assertEqual((len(self.texts()), self.texts()[0]), (30, "32"))

    def test_a_long_text_stays_whole(self):
        long = "ü 1234567" * 20_000
        self.copy(long)
        self.assertEqual(self.ask("use", "0").returncode, 0)
        self.assertTrue(self.texts() == [long] and self.board() == long)

    def test_an_old_one_is_used_again(self):
        for text in ("first", "second"):
            self.copy(text)
        self.assertEqual(self.ask("use", "1").returncode, 0)
        self.assertEqual((self.board(), self.texts()), ("first", ["first", "second"]))
        for wrong in ("2", "-1", "x"):
            self.assertNotEqual(self.ask("use", wrong).returncode, 0)
        self.assertEqual(self.board(), "first")

    def test_it_stays_when_its_program_is_closed(self):
        self.copy("kept")
        self.copy("", state="nil")
        self.assertEqual(self.board(), "kept")

    def test_a_secret_is_neither_kept_nor_offered_again(self):
        self.copy("before")
        (self.box / "types").write_text("text/plain\nx-kde-passwordManagerHint\n")
        self.copy("hunter2")
        self.copy("", state="nil")
        self.assertEqual((self.texts(), self.board()), (["before"], ""))

    def test_others_ask_it_like_the_one_of_kde(self):
        self.assertEqual(self.last(), 's ""')
        self.copy("for Android")
        self.assertEqual(self.last(), 's "for Android"')

    def test_nothing_reaches_the_disk_without_a_yes(self):
        self.copy("private")
        self.assertFalse(self.file.exists())

    def test_with_a_yes_it_stays_and_only_for_this_user(self):
        (self.box / "keep").write_text("true\n")
        self.copy("kept")
        self.assertEqual(self.file.stat().st_mode & 0o777, 0o600)
        self.stop()
        self.begin()
        self.assertEqual(self.texts(), ["kept"])

    def test_a_later_no_and_forgetting_both_remove_the_file(self):
        (self.box / "keep").write_text("true\n")
        self.copy("kept")
        self.assertEqual(self.ask("forget").returncode, 0)
        self.assertEqual((self.file.exists(), self.texts()), (False, []))
        self.copy("kept")
        self.assertTrue(self.file.exists())
        (self.box / "keep").write_text("false\n")
        self.copy("more")
        self.assertFalse(self.file.exists())

    def test_a_damaged_file_does_no_harm(self):
        (self.box / "keep").write_text("true\n")
        for bad, good in (("{", []), ("3", []), ('[1, "good"]', ["good"])):
            self.stop()
            self.file.parent.mkdir(parents=True, exist_ok=True)
            self.file.write_text(bad)
            self.begin()
            self.assertEqual(self.texts(), good)

    def test_only_the_watching_starts_again(self):
        self.copy("kept")
        subprocess.run(["pkill", "-g", str(self.service.pid), "sleep"], check=True)
        time.sleep(2)
        self.assertEqual(((self.box / "watches").read_text().count("."), self.texts()), (2, ["kept"]))


if __name__ == "__main__":
    unittest.main()
