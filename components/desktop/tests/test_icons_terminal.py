#!/usr/bin/env python3
"""The two icon families are complete, and the command line says what happened."""
import filecmp
import os
import re
import subprocess
import tempfile
import unittest
import xml.dom.minidom
from pathlib import Path

HERE = Path(__file__).resolve().parents[1]
ICONS = HERE / "files/usr/share/icons"


class Icons(unittest.TestCase):
    def test_what_is_kept_is_what_is_drawn(self):
        with tempfile.TemporaryDirectory() as tmp:
            (Path(tmp) / "hicolor/scalable/apps").mkdir(parents=True)
            subprocess.run(["python3", HERE / "draw_icons.py", tmp], check=True)
            for face, kinds in (("WisOs-Waterline", ("apps", "places")), ("WisOs-Horizon", ("apps", "places")), ("WisOs-Waterline-Thick", ("places",)), ("WisOs-Horizon-Thick", ("places",)), ("WisOs-Waterline-Yellow", ("places",)), ("WisOs-Horizon-Yellow", ("places",))):
                self.assertEqual((Path(tmp) / face / "index.theme").read_text(), (ICONS / face / "index.theme").read_text())
                for kind in kinds:
                    new, old = Path(tmp) / face / kind, ICONS / face / kind
                    names = sorted(one.name for one in new.iterdir())
                    self.assertEqual(names, sorted(one.name for one in old.iterdir()))
                    self.assertEqual(filecmp.cmpfiles(new, old, names, shallow=False)[1:], ([], []))

    def test_thick_folders_stand_for_every_folder(self):
        for face, kind in ((face, kind) for face in ("WisOs-Waterline", "WisOs-Horizon") for kind in ("Thick", "Yellow")):
            usual = {one.name for one in (ICONS / face / "places").iterdir() if "trash" not in one.name}
            second = {one.name for one in (ICONS / f"{face}-{kind}/places").iterdir()}
            self.assertEqual(usual - second, set())
            self.assertIn(f"Inherits={face},", (ICONS / f"{face}-{kind}/index.theme").read_text())
            source = (HERE.parent / "engine/src/files.rs").read_text()
            for colour in re.findall(r'"(\w+)"', re.search(r"const COLOURS[^=]*= \[([^]]*)", source)[1]):
                self.assertIn(f"folder-{colour}.svg", second)

    def test_both_families_have_the_same_names_and_are_good_svg(self):
        water, sky = ({str(one.relative_to(ICONS / face)) for one in (ICONS / face).rglob("*.svg")} for face in ("WisOs-Waterline", "WisOs-Horizon"))
        self.assertEqual(water, sky)
        for one in ICONS.glob("WisOs-*/*/*.svg"):
            xml.dom.minidom.parse(str(one))
            self.assertNotRegex(one.read_text(), "clip-path|<mask|<filter|<image")


class Terminal(unittest.TestCase):
    def line(self, commands, rc="", folder=None):
        with tempfile.TemporaryDirectory() as home:
            (Path(home) / ".bashrc").write_text(rc)
            (Path(home) / ".config").mkdir()
            place = Path(home) / (folder or "Music")
            place.mkdir()
            done = subprocess.run(["bash", "--noprofile", "--rcfile", HERE / "files/usr/share/wisos/terminal/bashrc", "-i"], cwd=place,
                                  input=commands + "\nexit\n", env={"HOME": home, "PATH": os.environ["PATH"], "TERM": "xterm", "LC_ALL": "C.UTF-8"},
                                  capture_output=True, text=True, timeout=20)
            return re.sub(r"\x1b\[[0-9;?]*[a-zA-Z]|[\x01\x02]", "", done.stdout + done.stderr)

    def test_place_and_failure_in_words(self):
        text = self.line("false")
        self.assertIn("Home  Music", text)
        self.assertIn("did not work (1)", text)

    def test_the_users_own_command_line_stays(self):
        self.assertNotIn("Home  Music", self.line("true", rc="PS1='mine> '"))

    def test_a_folders_name_is_never_a_command(self):
        text = self.line("true", folder="$(echo bad)`echo worse`")
        self.assertIn("$(echo bad)`echo worse`", text)

    def test_a_missing_program(self):
        self.assertIn('There is no program "gimpp" here.', self.line("gimpp"))


if __name__ == "__main__":
    unittest.main()
