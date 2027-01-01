#!/usr/bin/env python3
"""The keyboard layouts, with pretend tools and a short list of layouts."""
import json
import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

FILES = Path(__file__).resolve().parent.parent / "files/usr"
LIST = """! model
  pc104           Generic 104-key PC
! layout
  us              English (US)
  de              German
  custom          A user-defined custom Layout
! variant
  nodeadkeys      de: German (no dead keys)
  intl            us: English (US, intl., with dead keys)
! option
  grp             Switching to another layout
"""


@unittest.skipUnless(shutil.which("cargo"), "needs Rust")
class Keys(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        folder = tempfile.TemporaryDirectory()
        cls.addClassCleanup(folder.cleanup)
        subprocess.run([FILES.parents[2] / "engine/build.sh", folder.name], check=True)
        cls.tool = Path(folder.name) / "usr/lib/wisos/shell-keys"

    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.home = Path(folder.name)
        for name in ("kwriteconfig6", "busctl"):
            (self.home / name).write_text(f'#!/bin/sh\necho "{name} $*" >>"$HOME/calls"\n')
        (self.home / "localectl").write_text('#!/bin/sh\nprintf "System Locale: LANG=C\\n  X11 Layout: de,us\\n X11 Variant: nodeadkeys,\\n"\n')
        for name in ("kwriteconfig6", "busctl", "localectl"):
            (self.home / name).chmod(0o755)
        (self.home / "list").write_text(LIST)

    def run_tool(self, *words):
        (self.home / "calls").write_text("")
        done = subprocess.run([self.tool, *words], capture_output=True, text=True, check=False, env={
            "PATH": f"{self.home}:{os.environ['PATH']}", "HOME": str(self.home), "XDG_CONFIG_HOME": str(self.home), "XDG_CONFIG_DIRS": str(self.home / "xdg"), "WISOS_XKB": str(self.home / "list")})
        return done.returncode, done.stdout, (self.home / "calls").read_text().splitlines()

    def test_all_by_name_and_those_of_the_pc(self):
        found = json.loads(self.run_tool("get")[1])
        self.assertEqual([one["code"] for one in found["all"]], ["us", "us:intl", "de", "de:nodeadkeys"])
        self.assertEqual(found["now"], ["de:nodeadkeys", "us"])

    def test_what_the_user_chose_comes_first(self):
        (self.home / "kxkbrc").write_text("[Layout]\nLayoutList=us,de\nVariantList=,nodeadkeys\nUse=true\n")
        self.assertEqual(json.loads(self.run_tool("get")[1])["now"], ["us", "de:nodeadkeys"])

    def test_setting_keeps_both_lists_in_step_and_tells_the_window_manager(self):
        code, _, calls = self.run_tool("set", "us", "de:nodeadkeys")
        self.assertEqual(code, 0)
        self.assertTrue(calls[0].endswith("LayoutList us,de") and calls[1].endswith("VariantList ,nodeadkeys"), calls)
        self.assertEqual(calls[-1], "busctl --user emit /Layouts org.kde.keyboard reloadConfig")

    def test_nobody_is_left_without_a_keyboard(self):
        for words in ((), ("xx",), ("us", "xx"), ("us", "us"), ("de:intl",), ("custom",), ("us,de",), ("us", "de", "us:intl", "de:nodeadkeys", "us")):
            self.assertEqual(self.run_tool("set", *words)[::2], (1, []), words)


if __name__ == "__main__":
    unittest.main()
