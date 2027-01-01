#!/usr/bin/env python3
"""The helpers for the firewall and the printers, with pretend tools. Nothing of this PC is changed."""
import os
import shutil
import subprocess
import tempfile
import unittest
import xml.etree.ElementTree as xml
from pathlib import Path

FILES = Path(__file__).resolve().parent.parent / "files/usr"


@unittest.skipUnless(shutil.which("cargo"), "needs Rust")
@unittest.skipIf(os.geteuid() == 0, "with all rights it would use the real firewall")
class Wall(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        folder = tempfile.TemporaryDirectory()
        cls.addClassCleanup(folder.cleanup)
        cls.home = Path(folder.name)
        subprocess.run([FILES.parents[2] / "engine/build.sh", folder.name], check=True)
        cls.tool = cls.home / "usr/lib/wisos/shell-wall"
        for name in ("ufw", "pkexec", "lpadmin", "lpstat", "lpoptions", "lp", "cancel", "cupsenable"):
            (cls.home / name).write_text(f'#!/bin/sh\necho "{name} $*" >>"$CALLS"\n')
            (cls.home / name).chmod(0o755)

    def ran(self, *words, tool=None):
        calls = self.home / "calls"
        calls.write_text("")
        done = subprocess.run([tool or self.tool, *words], capture_output=True, text=True, check=False, env={"PATH": f"{self.home}:{os.environ['PATH']}", "WISOS_UFW": str(self.home / "ufw"), "CALLS": str(calls)})
        return done.returncode, calls.read_text().splitlines()

    def test_named_doors_open_and_close(self):
        self.assertEqual(self.ran("change", "phone"), (0, ["ufw allow 1714:1764/udp", "ufw allow 1714:1764/tcp"]))
        self.assertEqual(self.ran("change", "terminal-"), (0, ["ufw delete allow 22/tcp"]))
        self.assertEqual(self.ran("change", "on"), (0, ["ufw --force enable"]))

    def test_nothing_else_gets_through(self):
        for words in (("change", "80/tcp"), ("change", "phone; reboot"), ("change", "--force"), ("change", ""), ("change", "-"), ("change", "on-"), ("change",), ("change", "phone", "files"), ()):
            self.assertEqual(self.ran(*words), (2, []), words)

    def test_a_change_goes_through_the_question_for_the_password(self):
        self.assertEqual(self.ran("set", "off"), (0, [f"pkexec {self.tool} change off"]))

    def test_printers(self):
        tool = self.tool.with_name("shell-print")
        self.assertEqual(self.ran("use", "Office", tool=tool), (0, ["lpoptions -d Office"]))
        self.assertEqual(self.ran("remove", "Office", tool=tool), (0, [f"pkexec {tool} change remove Office"]))
        self.assertEqual(self.ran("change", "remove", "Office", tool=tool), (0, ["lpadmin -x Office"]))
        # One that CUPS did not find itself is never added, whatever the name looks like.
        self.assertEqual(self.ran("change", "add", "Hall", tool=tool), (1, ["lpstat -l -e"]))
        for words in (("change", "remove", "-x"), ("change", "add", "ipp://a/b"), ("change", "reboot", "Office"), ("change", "add"), ("use", "-d"), ("add", "a b"), ()):
            self.assertEqual(self.ran(*words, tool=tool), (2, []), words)
        actions = list(xml.parse(FILES / "share/polkit-1/actions/org.wisos.print.policy").iter("action"))
        self.assertEqual([(one.get("id"), one.find("defaults/allow_active").text, [note.text for note in one.iter("annotate")]) for one in actions],
                         [("org.wisos.print.change", "auth_admin_keep", ["/usr/lib/wisos/shell-print", "change"])])

    def test_only_looking_is_free(self):
        free = {}
        for action in xml.parse(FILES / "share/polkit-1/actions/org.wisos.wall.policy").iter("action"):
            notes = {one.get("key").rsplit(".", 1)[1]: one.text for one in action.iter("annotate")}
            self.assertEqual(notes["path"], "/usr/lib/wisos/shell-wall")
            free[notes["argv1"]] = action.find("defaults/allow_active").text
        self.assertEqual(free, {"look": "yes", "change": "auth_admin_keep"})


if __name__ == "__main__":
    unittest.main()
