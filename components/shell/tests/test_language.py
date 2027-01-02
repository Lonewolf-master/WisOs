#!/usr/bin/env python3
"""The language and the country, with pretend tools and a system folder of its own."""
import json
import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

FILES = Path(__file__).resolve().parent.parent / "files/usr"
TOOLS = {
    "locale": 'cat "$BOX/made"',
    "locale-gen": '[ -e "$BOX/broken" ] && exit 1; grep -v "^#" "$WISOS_ETC/locale.gen" | sed "s/UTF-8 UTF-8/utf8/; s/ UTF-8//" >"$BOX/made"',
    # Like the true one: nothing of the user's surroundings but what the test needs.
    "pkexec": 'echo "asked $2 $3" >>"$BOX/calls"; [ -e "$BOX/refused" ] && exit 126; shift; exec "$TOOL" "$@"',
    "kwriteconfig6": 'echo "$*" >>"$BOX/calls"',
}


@unittest.skipUnless(shutil.which("cargo"), "needs Rust")
class Language(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        folder = tempfile.TemporaryDirectory()
        cls.addClassCleanup(folder.cleanup)
        subprocess.run([FILES.parents[2] / "engine/build.sh", folder.name], check=True)
        cls.tool = Path(folder.name) / "usr/lib/wisos/shell-language"

    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.box = Path(folder.name)
        for name, words in TOOLS.items():
            (self.box / name).write_text(f"#!/bin/sh\n{words}\n")
            (self.box / name).chmod(0o755)
        (self.box / "i18n/locales").mkdir(parents=True)
        (self.box / "i18n/SUPPORTED").write_text("de_DE.UTF-8 UTF-8\nde_DE ISO-8859-1\nen_US.UTF-8 UTF-8\nsr_RS@latin UTF-8\nC.UTF-8 UTF-8\n")
        (self.box / "i18n/locales/de_DE").write_text('LC_IDENTIFICATION\nlanguage   "German"\nterritory  "Germany"\n')
        (self.box / "etc").mkdir()
        self.list = self.box / "etc/locale.gen"
        self.list.write_text("# de_DE.UTF-8 UTF-8\nen_US.UTF-8 UTF-8\n")
        (self.box / "made").write_text("C\nC.utf8\nen_US.utf8\n")
        (self.box / "calls").write_text("")

    def run_tool(self, *words):
        return subprocess.run([self.tool, *words], capture_output=True, text=True, check=False, env={
            "PATH": f"{self.box}:{os.environ['PATH']}", "BOX": str(self.box), "TOOL": str(self.tool), "HOME": str(self.box), "XDG_CONFIG_HOME": str(self.box), "XDG_CONFIG_DIRS": str(self.box / "xdg"),
            "WISOS_I18N": str(self.box / "i18n"), "WISOS_ETC": str(self.box / "etc"), "LANG": "en_US.UTF-8"})

    def calls(self):
        return (self.box / "calls").read_text()

    def test_what_there_is(self):
        found = json.loads(self.run_tool("get").stdout)
        self.assertEqual((found["language"], found["country"]), ("en_US.UTF-8", "en_US.UTF-8"))
        self.assertEqual([one["code"] for one in found["all"]], ["de_DE.UTF-8", "en_US.UTF-8", "sr_RS@latin"])
        self.assertEqual(found["all"][0], {"code": "de_DE.UTF-8", "language": "German", "country": "Germany"})

    def test_a_new_language_is_made_once_and_the_country_stays(self):
        self.assertEqual(self.run_tool("language", "de_DE.UTF-8").returncode, 0)
        self.assertIn("de_DE.UTF-8 UTF-8\n", self.list.read_text().splitlines(keepends=True))
        self.assertIn("--group Formats --key LANG de_DE.UTF-8", self.calls())
        self.assertIn("--group Translations --key LANGUAGE de_DE\n", self.calls())
        self.assertIn("--key LC_MONETARY en_US.UTF-8", self.calls())
        self.assertEqual(self.run_tool("country", "de_DE.UTF-8").returncode, 0)
        self.assertIn("--key LC_MONETARY de_DE.UTF-8", self.calls())
        self.assertEqual(self.calls().count("asked"), 1)

    def test_one_that_is_there_needs_no_password(self):
        self.assertEqual(self.run_tool("country", "en_US.UTF-8").returncode, 0)
        self.assertNotIn("asked", self.calls())

    def test_a_no_changes_nothing(self):
        (self.box / "refused").touch()
        before = self.list.read_text()
        self.assertNotEqual(self.run_tool("language", "de_DE.UTF-8").returncode, 0)
        self.assertEqual((self.calls(), self.list.read_text()), ("asked make de_DE.UTF-8\n", before))

    def test_when_linux_fails_the_list_is_as_before(self):
        (self.box / "broken").touch()
        before = self.list.read_text()
        self.assertNotEqual(self.run_tool("make", "de_DE.UTF-8").returncode, 0)
        self.assertEqual(self.list.read_text(), before)

    def test_only_what_linux_knows(self):
        before = self.list.read_text()
        for code in ("xx_XX.UTF-8", "de_DE.UTF-8 UTF-8\nroot", "../de_DE", "", "C.UTF-8"):
            for what in ("make", "language", "country"):
                self.assertNotEqual(self.run_tool(what, code).returncode, 0)
        self.assertEqual((self.calls(), self.list.read_text()), ("", before))


if __name__ == "__main__":
    unittest.main()
