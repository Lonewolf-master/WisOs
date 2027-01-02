#!/usr/bin/env python3
"""Menus of programs, hot corners, the stage, stacks and full-screen desktops."""
import importlib.machinery
import importlib.util
import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

sys.dont_write_bytecode = True
FILES = Path(__file__).resolve().parents[1] / "files"


def load(name):
    loader = importlib.machinery.SourceFileLoader(name.replace("-", "_"), str(FILES / "usr/lib/wisos" / name))
    module = importlib.util.module_from_spec(importlib.util.spec_from_loader(loader.name, loader))
    loader.exec_module(module)
    return module


menu = load("shell-menu")


# Writes the settings as KDE's writer does, and remembers who was called.
WRITER = r"""#!/usr/bin/env python3
import configparser, os, sys
words = sys.argv[1:]
open(os.environ["CALLS"], "a").write(" ".join(["kwriteconfig6", *words]) + "\n")
path = os.path.join(os.environ["XDG_CONFIG_HOME"], words[words.index("--file") + 1])
all = configparser.ConfigParser(interpolation=None)
all.optionxform = str
all.read(path)
group, key = words[words.index("--group") + 1], words[words.index("--key") + 1]
all.has_section(group) or all.add_section(group)
all[group][key] = words[-1]
all.write(open(path, "w"), space_around_delimiters=False)
"""


@unittest.skipUnless(shutil.which("cargo"), "needs Rust")
class Corners(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        folder = tempfile.TemporaryDirectory()
        cls.addClassCleanup(folder.cleanup)
        subprocess.run([FILES.parents[1] / "engine/build.sh", folder.name], check=True)
        cls.tool = Path(folder.name) / "usr/lib/wisos/shell-desk"

    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.home = Path(folder.name)
        self.calls = self.home / "calls"
        self.calls.write_text("")
        for name, text in (("kwriteconfig6", WRITER), ("busctl", '#!/bin/bash\necho "busctl $*" >>"$CALLS"\n'), ("kdialog", '#!/bin/bash\necho "/some/my é folder"\n')):
            (self.home / name).write_text(text)
            (self.home / name).chmod(0o755)

    def run_tool(self, *words):
        return subprocess.run([self.tool, *words], capture_output=True, text=True, check=False, env={
            "PATH": f"{self.home}:{os.environ['PATH']}", "HOME": str(self.home), "XDG_CONFIG_HOME": str(self.home), "XDG_CONFIG_DIRS": str(self.home / "xdg"), "CALLS": str(self.calls)})

    def state(self):
        return json.loads(self.run_tool("state").stdout)

    def test_a_new_user_has_the_overview_in_one_corner(self):
        self.assertEqual(self.state(), {"corners": {"topleft": "windows", "topright": "none", "bottomleft": "none", "bottomright": "none"}, "fullscreen": False})

    def test_a_corner_does_one_thing_at_a_time(self):
        for what in ("program", "lock", "desktops", "desk", "windows", "none"):
            self.assertEqual(self.run_tool("corner", "topleft", what).returncode, 0)
            self.assertEqual(self.state()["corners"]["topleft"], what)

    def test_other_corners_stay(self):
        self.run_tool("corner", "bottomright", "windows")
        self.assertIn("\nBorderActivate=7,3\n", (self.home / "kwinrc").read_text())
        self.run_tool("corner", "topleft", "none")
        self.assertEqual(self.state()["corners"], {"topleft": "none", "topright": "none", "bottomleft": "none", "bottomright": "windows"})

    def test_full_screen_names_and_folders(self):
        self.assertEqual(self.run_tool("fullscreen", "on").returncode, 0)
        self.assertTrue(self.state()["fullscreen"])
        self.run_tool("rename", "0" * 36, " -a name " + "x" * 60)
        self.assertIn(f"setDesktopName ss -- {'0' * 36} -a name {'x' * 32}\n", self.calls.read_text())
        self.assertEqual(self.run_tool("folder").stdout, "file:///some/my%20%C3%A9%20folder\n")

    def test_desktops_come_go_and_change(self):
        ident = "0" * 36
        for words, said in ((("add", "2"), "createDesktop us 2 "), (("remove", ident), f"removeDesktop s {ident}"), (("go", ident), f"VirtualDesktopManager current s {ident}")):
            self.assertEqual(self.run_tool(*words).returncode, 0, words)
            self.assertIn(said, self.calls.read_text())

    def test_odd_words_are_refused(self):
        for words in ([], ["corner", "middle", "lock"], ["corner", "topleft", "rm"], ["rename", "x", "y"], ["rename", "0" * 36, " "], ["fullscreen", "yes"], ["add", "-1"], ["add"], ["remove", "1"], ["go", "--help"]):
            self.assertEqual(self.run_tool(*words).returncode, 2, words)
        self.assertEqual(self.calls.read_text(), "")


class Menus(unittest.TestCase):
    def test_entries_are_cleaned(self):
        nodes = [(1, {"type": "separator"}, []), (2, {"label": "_Open__all", "shortcut": [["Control", "O"]]}, []), (3, {"type": "separator"}, []), (4, {"type": "separator"}, []),
                 (5, {"label": "gone", "visible": False}, []), (6, {"label": "Show", "toggle-type": "checkmark", "toggle-state": 1, "enabled": False}, []),
                 (7, {"label": "More", "children-display": "submenu"}, []), (8, {"type": "separator"}, [])]
        found = menu.entries(nodes)
        self.assertEqual([one.get("text", "-") for one in found], ["Open_all", "-", "Show", "More"])
        self.assertEqual(found[0]["keys"], "Ctrl+O")
        self.assertTrue(found[2]["ticked"] and not found[2]["on"] and found[3]["more"])


PROGRAM = """
import dbus, dbus.service
from dbus.mainloop.glib import DBusGMainLoop
from gi.repository import GLib
DBusGMainLoop(set_as_default=True)
bus = dbus.SessionBus()
class Menu(dbus.service.Object):
    @dbus.service.method("com.canonical.dbusmenu", in_signature="i", out_signature="b")
    def AboutToShow(self, number):
        return False
    @dbus.service.method("com.canonical.dbusmenu", in_signature="iias", out_signature="u(ia{sv}av)")
    def GetLayout(self, number, depth, names):
        words = ["&File", "&Edit"] if number == 0 else ["New"]
        words = [word.replace("&", "_") for word in words]
        empty = dbus.Array([], signature="v")
        nodes = [dbus.Struct((dbus.Int32(number * 10 + i + 1), dbus.Dictionary({"label": word}, signature="sv"), empty), signature="ia{sv}av") for i, word in enumerate(words)]
        return dbus.UInt32(1), (number, dbus.Dictionary({}, signature="sv"), dbus.Array(nodes, signature="v"))
menu = Menu(bus, "/MenuBar/2")
print(bus.get_unique_name(), flush=True)
GLib.MainLoop().run()
"""


def has_dbus():
    return shutil.which("dbus-run-session") and subprocess.run(["/usr/bin/python3", "-c", "import dbus, gi"], capture_output=True).returncode == 0


class RealBus(unittest.TestCase):
    """The helper against a program that hands over its menus, on a bus of its own."""

    @unittest.skipUnless(has_dbus(), "needs dbus")
    def test_menus_come_over_the_bus(self):
        inside = """
import json, subprocess, sys
program = subprocess.Popen(["/usr/bin/python3", "-c", sys.argv[1]], stdout=subprocess.PIPE, text=True)
name = program.stdout.readline().strip()
helper = subprocess.Popen(["/usr/bin/python3", sys.argv[2]], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True)
for number in (0, 1):
    helper.stdin.write(json.dumps({"read": [name, "/MenuBar/2", number]}) + "\\n")
    helper.stdin.flush()
    print([one["text"] for one in json.loads(helper.stdout.readline())["entries"]])
helper.stdin.close(); helper.wait(5); program.kill()
"""
        done = subprocess.run(["dbus-run-session", "--", "/usr/bin/python3", "-c", inside, PROGRAM, FILES / "usr/lib/wisos/shell-menu"], capture_output=True, text=True, timeout=30)
        self.assertEqual(done.stdout.splitlines(), ["['File', 'Edit']", "['New']"], done.stderr)


class Rules(unittest.TestCase):
    @unittest.skipUnless(shutil.which("node"), "needs node")
    def test_stage_stacks_and_full_screen(self):
        done = subprocess.run(["node", Path(__file__).parent / "desk_check.js", FILES / "usr/share/wisos/shell/desk.js",
                               FILES / "usr/share/kwin/scripts/wisos-fullscreen/contents/code/main.js"], capture_output=True, text=True)
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)


if __name__ == "__main__":
    unittest.main(buffer=True)
