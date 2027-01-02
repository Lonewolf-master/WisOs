#!/usr/bin/env python3
"""What starts by itself and what opens what, in a home folder of its own."""
import json
import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

FILES = Path(__file__).resolve().parent.parent / "files/usr"
# Writes like KDE's writer, but only this one file matters here.
WRITER = r"""#!/usr/bin/env python3
import os, sys
words = sys.argv[1:]
open(os.environ["CALLS"], "a").write(" ".join(words) + "\n")
file, group, key, value = words[1], words[3], words[5], words[6]
path = os.environ["XDG_CONFIG_HOME"] + "/" + file
old = open(path).read().splitlines() if os.path.exists(path) else []
old = [one for one in old if not one.startswith(key + "=")]
if f"[{group}]" not in old: old.append(f"[{group}]")
old.insert(old.index(f"[{group}]") + 1, f"{key}={value}")
open(path, "w").write("\n".join(old) + "\n")
"""


def entry(name, kinds="", more=""):
    return f"[Desktop Entry]\nType=Application\nName={name}\nName[de]={name} auf Deutsch\nIcon=i\nExec=true\nMimeType={kinds}\n{more}\n[Desktop Action new]\nName=Other\nHidden=true\n"


@unittest.skipUnless(shutil.which("cargo"), "needs Rust")
class Starts(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        folder = tempfile.TemporaryDirectory()
        cls.addClassCleanup(folder.cleanup)
        subprocess.run([FILES.parents[2] / "engine/build.sh", folder.name], check=True)
        cls.tool = Path(folder.name) / "usr/lib/wisos/shell-programs"

    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.home = Path(folder.name)
        self.apps = self.home / "system/applications"
        (self.apps / "kde").mkdir(parents=True)
        for name, text in {"kwriteconfig6": WRITER, "kbuildsycoca6": '#!/bin/sh\necho again >>"$CALLS"\n'}.items():
            (self.home / name).write_text(text)
            (self.home / name).chmod(0o755)
        for name, text in {
            "fox.desktop": entry("Fox", "x-scheme-handler/https;text/html;"), "sea.desktop": entry("Sea", "x-scheme-handler/https;x-scheme-handler/http;"),
            "text.desktop": entry("Text", "text/plain;"), "gone.desktop": entry("Gone", "text/plain;", "TryExec=not-there-at-all"),
            "other.desktop": entry("Other", "text/plain;", "OnlyShowIn=GNOME;"), "kde/deep.desktop": entry("Deep", "text/plain;"),
            "old.desktop": entry("Old", "text/plain;", "NoDisplay=true")}.items():
            (self.apps / name).write_text(text)
        self.auto = self.home / "config/autostart"

    def run_tool(self, *words, language="C"):
        calls = self.home / "calls"
        calls.write_text("")
        done = subprocess.run([self.tool, *words], capture_output=True, text=True, check=False, env={
            "PATH": f"{self.home}:{os.environ['PATH']}", "HOME": str(self.home), "XDG_CONFIG_HOME": str(self.home / "config"), "XDG_CONFIG_DIRS": str(self.home / "xdg"),
            "XDG_DATA_HOME": str(self.home / "own"), "XDG_DATA_DIRS": str(self.home / "system"), "CALLS": str(calls), "LANG": language})
        self.calls = calls.read_text()
        return done.returncode

    def get(self, **more):
        done = subprocess.run([self.tool, "get"], capture_output=True, text=True, check=True, env={
            "PATH": os.environ["PATH"], "HOME": str(self.home), "XDG_CONFIG_HOME": str(self.home / "config"), "XDG_CONFIG_DIRS": str(self.home / "xdg"),
            "XDG_DATA_HOME": str(self.home / "own"), "XDG_DATA_DIRS": str(self.home / "system"), **more})
        return json.loads(done.stdout)

    def kind(self, name):
        return next(one for one in self.get()["opens"] if one["kind"] == name)

    def test_any_ending(self):
        (self.home / "config").mkdir()
        (self.home / "system/mime").mkdir()
        (self.home / "system/mime/globs2").write_text("# comment\n50:text/x-rust:*.rs\n50:application/x-odd:*.odd\n40:text/wrong:*.rs\n50:text/html:*.html\n")
        (self.home / "system/mime/subclasses").write_text("text/x-rust text/plain\n")
        ask = lambda word: json.loads(subprocess.run([self.tool, "ending", word], capture_output=True, text=True, check=True, env={
            "PATH": os.environ["PATH"], "HOME": str(self.home), "XDG_CONFIG_HOME": str(self.home / "config"), "XDG_CONFIG_DIRS": str(self.home / "xdg"),
            "XDG_DATA_HOME": str(self.home / "own"), "XDG_DATA_DIRS": str(self.home / "system")}).stdout)
        code = ask(".RS")
        self.assertEqual((code["kind"], [one["id"] for one in code["options"]]), ("text/x-rust", ["kde-deep.desktop", "text.desktop"]))
        self.assertEqual([one["id"] for one in ask("html")["options"]], ["fox.desktop", "kde-deep.desktop", "text.desktop"])
        self.assertEqual((ask("odd")["kind"], ask("odd")["options"], ask("nope")["kind"]), ("application/x-odd", [], ""))
        self.assertEqual(self.run_tool("opens", "rs", "text.desktop"), 0)
        self.assertEqual(ask("rs")["now"], "text.desktop")
        for words in (("opens", "rs", "sea.desktop"), ("opens", "nope", "text.desktop")):
            self.assertEqual((self.run_tool(*words), self.calls), (1, ""))

    def test_only_programs_that_are_here_can_be_chosen(self):
        self.assertEqual([one["id"] for one in self.kind("texts")["options"]], ["kde-deep.desktop", "text.desktop"])
        self.assertEqual(self.kind("mail"), {"kind": "mail", "now": "", "options": []})

    def test_a_hidden_program_is_only_offered_while_it_is_in_use(self):
        self.assertNotIn("old.desktop", [one["id"] for one in self.kind("texts")["options"]])
        (self.home / "config").mkdir()
        (self.home / "config/mimeapps.list").write_text("[Default Applications]\ntext/plain=old.desktop\n")
        self.assertIn("old.desktop", [one["id"] for one in self.kind("texts")["options"]])

    def test_names_in_the_language_of_the_user(self):
        opens = self.get(LANG="de_DE.UTF-8")["opens"]
        self.assertEqual(opens[0]["options"][0]["name"], "Fox auf Deutsch")

    def test_what_opens_is_set_for_all_it_can_open(self):
        (self.home / "config").mkdir()
        self.assertEqual(self.run_tool("open", "web", "fox.desktop"), 0)
        self.assertIn("Applications --key text/html fox.desktop;", self.calls)
        self.assertNotIn("x-scheme-handler/http ", self.calls)
        self.assertIn("kdeglobals --group General --key BrowserApplication fox.desktop", self.calls)
        self.assertTrue(self.calls.endswith("again\n"))
        self.assertEqual(self.kind("web")["now"], "fox.desktop")

    def test_what_the_user_chose_comes_before_the_system_and_what_is_gone_is_passed_over(self):
        for folder, text in {"xdg": "text.desktop", "config": "gone.desktop;kde-deep.desktop;"}.items():
            (self.home / folder).mkdir()
            (self.home / folder / "mimeapps.list").write_text(f"[Added Associations]\ntext/plain=no.desktop\n[Default Applications]\ntext/plain={text}\n")
        self.assertEqual(self.kind("texts")["now"], "kde-deep.desktop")

    def test_wrong_words_change_nothing(self):
        for words in (("open", "web", "text.desktop"), ("open", "nothing", "fox.desktop"), ("open", "web", "../fox.desktop"), ("add", "../../x.desktop"), ("add", "gone.desktop"),
                      ("start", "fox.desktop", "off"), ("remove", "fox.desktop")):
            self.assertEqual((self.run_tool(*words), self.calls), (1, ""), words)
        self.assertEqual((self.run_tool("start", "fox.desktop", "maybe"), self.run_tool()), (2, 2))
        self.assertFalse(self.auto.exists())

    def test_a_program_starts_by_itself_and_stops_doing_so(self):
        self.assertEqual(self.run_tool("add", "fox.desktop"), 0)
        self.assertEqual([(one["id"], one["on"]) for one in self.get()["starts"]], [("fox.desktop", True)])
        self.assertEqual(self.run_tool("start", "fox.desktop", "off"), 0)
        self.assertFalse(self.get()["starts"][0]["on"])
        text = (self.auto / "fox.desktop").read_text()
        # Only the one line; the part below belongs to something else.
        self.assertEqual((text.count("Hidden=true"), text.replace("Hidden=true\n", "", 1)), (2, (self.apps / "fox.desktop").read_text()))
        self.assertEqual(self.run_tool("start", "fox.desktop", "on"), 0)
        self.assertTrue(self.get()["starts"][0]["on"])
        self.assertEqual((self.run_tool("remove", "fox.desktop"), self.get()["starts"]), (0, []))

    def test_what_the_user_wrote_is_never_removed(self):
        self.auto.mkdir(parents=True)
        (self.auto / "mine.desktop").write_text(entry("Mine"))
        self.assertEqual((self.run_tool("remove", "mine.desktop"), (self.auto / "mine.desktop").exists()), (1, True))

    def test_the_program_behind_a_link_is_not_hidden(self):
        self.auto.mkdir(parents=True)
        (self.auto / "sea.desktop").symlink_to(self.apps / "sea.desktop")
        before = (self.apps / "sea.desktop").read_text()
        self.assertEqual(self.run_tool("start", "sea.desktop", "off"), 0)
        self.assertEqual(((self.apps / "sea.desktop").read_text(), (self.auto / "sea.desktop").is_symlink()), (before, False))


if __name__ == "__main__":
    unittest.main()
