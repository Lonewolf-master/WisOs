#!/usr/bin/env python3
"""Brightness and night light, with pretend KDE services."""
import os
import subprocess
import tempfile
import unittest
from pathlib import Path

TOOL = Path(__file__).resolve().parent.parent / "files/usr/lib/wisos/shell-light"
BUS = r"""#!/bin/bash
echo "$@" >>"$CALLS"
case "$*" in
*keyboardBrightnessMax) [[ -n "$KEYS" ]] && echo "i 3" ;;
*keyboardBrightness) echo "i 2" ;;
*DisplaysDBusNames) echo "$SCREENS" ;;
*MaxBrightness) echo "i 2000" ;;
*Brightness) echo "i 1000" ;;
*available) [[ -n "$NIGHT" ]] && echo "b true" ;;
*enabled) echo "b $NIGHT" ;;
*daylight) echo "b true" ;;
esac
"""


class Light(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.folder = Path(folder.name)
        for name, text in {"busctl": BUS, "kwriteconfig6": '#!/bin/bash\necho "$@" >>"$CALLS"\n'}.items():
            (self.folder / name).write_text(text)
            (self.folder / name).chmod(0o755)

    def run_tool(self, *words, screens='as 2 "display0" "display1"', night="true", keys=""):
        calls = self.folder / "calls"
        calls.write_text("")
        done = subprocess.run([TOOL, *words], capture_output=True, text=True, check=False, env={
            "PATH": f"{self.folder}:{os.environ['PATH']}", "CALLS": str(calls), "SCREENS": screens, "NIGHT": night, "KEYS": keys})
        return done, calls.read_text()

    def test_state(self):
        self.assertEqual(self.run_tool("state")[0].stdout, "50 on day none\n")
        self.assertEqual(self.run_tool("state", night="false")[0].stdout, "50 off day none\n")

    def test_a_pc_without_them(self):
        for screens in ("as 0", ""):
            done, _ = self.run_tool("state", screens=screens, night="")
            self.assertEqual((done.returncode, done.stdout), (0, "none none day none\n"))
            self.assertEqual(self.run_tool("brightness", "50", screens=screens)[0].returncode, 0)

    def test_every_screen_and_never_dark(self):
        for asked, level in (("40", 800), ("0", 100), ("08", 160), ("300", 2000)):
            done, calls = self.run_tool("brightness", asked)
            self.assertEqual(done.returncode, 0, done.stderr)
            for screen in ("display0", "display1"):
                self.assertIn(f"{screen} org.kde.ScreenBrightness.Display SetBrightness iu {level} 1", calls)

    def test_light_of_the_keyboard(self):
        self.assertEqual(self.run_tool("state", keys="yes")[0].stdout, "50 on day 67\n")
        for asked, level in (("67", 2), ("0", 0), ("300", 3)):
            self.assertIn(f"setKeyboardBrightness i {level}\n", self.run_tool("keys", asked, keys="yes")[1])
        done, calls = self.run_tool("keys", "50")
        self.assertEqual(done.returncode, 1)
        self.assertNotIn("setKeyboardBrightness", calls)

    def test_night(self):
        self.assertIn("--key Active --type bool false", self.run_tool("night", "off")[1])

    def test_wrong_words_change_nothing(self):
        for words in (("brightness", "a[0]"), ("brightness",), ("night", "maybe"), ("keys", "-1"), ()):
            done, calls = self.run_tool(*words)
            self.assertEqual((done.returncode, calls), (2, ""))


if __name__ == "__main__":
    unittest.main()
