#!/usr/bin/env python3
"""Menus of programs, hot corners, the stage, stacks and full-screen desktops."""
import importlib.machinery
import importlib.util
import shutil
import subprocess
import sys
import unittest
from pathlib import Path
from unittest import mock

sys.dont_write_bytecode = True
FILES = Path(__file__).resolve().parents[1] / "files"


def load(name):
    loader = importlib.machinery.SourceFileLoader(name.replace("-", "_"), str(FILES / "usr/lib/wisos" / name))
    module = importlib.util.module_from_spec(importlib.util.spec_from_loader(loader.name, loader))
    loader.exec_module(module)
    return module


desk, menu = load("shell-desk"), load("shell-menu")


class Corners(unittest.TestCase):
    def setUp(self):
        self.kept, self.asked = {}, []

        def run(*command, seconds=10):
            self.asked.append(command)
            words = dict(zip(command[1::2], command[2::2]))
            if command[0] == "kreadconfig6":
                return True, self.kept.get((words["--group"], words["--key"]), words["--default"])
            if command[0] == "kwriteconfig6":
                self.kept[words["--group"], words["--key"]] = command[-1]
            return True, ""

        patch = mock.patch.object(desk, "run", run)
        patch.start()
        self.addCleanup(patch.stop)

    def test_a_new_user_has_the_overview_in_one_corner(self):
        self.assertEqual(desk.corners(), {"topleft": "windows", "topright": "none", "bottomleft": "none", "bottomright": "none"})

    def test_a_corner_does_one_thing_at_a_time(self):
        for what in ("program", "lock", "desktops", "desk", "windows", "none"):
            self.assertEqual(desk.main(["corner", "topleft", what]), 0)
            self.assertEqual(desk.corners()["topleft"], what)

    def test_other_corners_stay(self):
        desk.main(["corner", "bottomright", "windows"])
        self.assertEqual(self.kept["Effect-overview", "BorderActivate"], "7,3")
        desk.main(["corner", "topleft", "none"])
        self.assertEqual(desk.corners(), {"topleft": "none", "topright": "none", "bottomleft": "none", "bottomright": "windows"})

    def test_odd_words_are_refused(self):
        for words in ([], ["corner", "middle", "lock"], ["corner", "topleft", "rm"], ["rename", "x", "y"], ["rename", "0" * 36, " "], ["fullscreen", "yes"]):
            self.assertEqual(desk.main(words), 2, words)
        self.assertEqual(self.asked, [])


class Menus(unittest.TestCase):
    def test_entries_are_cleaned(self):
        nodes = [(1, {"type": "separator"}, []), (2, {"label": "_Open__all", "shortcut": [["Control", "O"]]}, []), (3, {"type": "separator"}, []), (4, {"type": "separator"}, []),
                 (5, {"label": "gone", "visible": False}, []), (6, {"label": "Show", "toggle-type": "checkmark", "toggle-state": 1, "enabled": False}, []),
                 (7, {"label": "More", "children-display": "submenu"}, []), (8, {"type": "separator"}, [])]
        found = menu.entries(nodes)
        self.assertEqual([one.get("text", "-") for one in found], ["Open_all", "-", "Show", "More"])
        self.assertEqual(found[0]["keys"], "Ctrl+O")
        self.assertTrue(found[2]["ticked"] and not found[2]["on"] and found[3]["more"])


class Rules(unittest.TestCase):
    @unittest.skipUnless(shutil.which("node"), "needs node")
    def test_stage_stacks_and_full_screen(self):
        done = subprocess.run(["node", Path(__file__).parent / "desk_check.js", FILES / "usr/share/wisos/shell/desk.js",
                               FILES / "usr/share/kwin/scripts/wisos-fullscreen/contents/code/main.js"], capture_output=True, text=True)
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)


if __name__ == "__main__":
    unittest.main(buffer=True)
