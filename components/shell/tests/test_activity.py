#!/usr/bin/env python3
"""What wisos-activity tells the shell, with a pretend shell."""
import os
import subprocess
import tempfile
import unittest
from pathlib import Path

TOOL = Path(__file__).resolve().parent.parent / "trial/usr/bin/wisos-activity"


class Activity(unittest.TestCase):
    def run_tool(self, *words, status=0):
        with tempfile.TemporaryDirectory() as folder:
            shell, calls = Path(folder, "quickshell"), Path(folder, "calls")
            shell.write_text(f'#!/bin/bash\nprintf "%s|" "$@" >>"{calls}"\nexit {status}\n')
            shell.chmod(0o755)
            done = subprocess.run([TOOL, *words], capture_output=True, text=True, check=False, env={"PATH": f"{folder}:{os.environ['PATH']}"})
            return done.returncode, calls.read_text().split("|call|activities|")[-1] if calls.exists() else ""

    def test_show_and_end(self):
        self.assertEqual(self.run_tool("copy", "Copying photos", "40", "12 of 30"), (0, "show|copy| Copying photos| 12 of 30|40|"))
        self.assertEqual(self.run_tool("copy", "Copying photos"), (0, "show|copy| Copying photos| |999|"))
        self.assertEqual(self.run_tool("copy", "--end"), (0, "end|copy|"))

    def test_without_our_shell_it_is_no_error(self):
        self.assertEqual(self.run_tool("copy", "Copying", status=1)[0], 0)

    def test_wrong_words(self):
        for words in ((), ("copy",), ("", "x"), ("--end", "x"), ("copy", "x", "101"), ("copy", "x", "-3"), ("copy", "x", "half")):
            self.assertEqual(self.run_tool(*words), (2, ""), words)


if __name__ == "__main__":
    unittest.main()
