#!/usr/bin/env python3
"""The names of the included programs, in a pretend system."""
import os
import subprocess
import tempfile
import unittest
from pathlib import Path

FILES = Path(__file__).resolve().parent.parent / "files"
DOLPHIN = """[Desktop Entry]
Name=Dolphin
Name[de]=Dolphin
GenericName=File Manager
Exec=dolphin %u
Keywords=files;folders;
Actions=new;

[Desktop Action new]
Name=New Window
Exec=dolphin --new-window
"""


class Names(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name)
        self.source, self.target = self.root / "usr/share/applications", self.root / "usr/local/share/applications"
        self.source.mkdir(parents=True)
        (self.root / "usr/share/wisos").mkdir()
        (self.root / "usr/share/wisos/program-names.conf").write_text("# x = y\norg.kde.dolphin = Files\norg.kde.konqueror = -\nmissing = Nothing\n")
        (self.source / "org.kde.dolphin.desktop").write_text(DOLPHIN)
        (self.source / "org.kde.konqueror.desktop").write_text("[Desktop Entry]\nName=Konqueror\nExec=konqueror\nX-KDE-Shortcuts=Meta+E\nActions=new;\n\n[Desktop Action new]\nName=New\nExec=konqueror new\nX-KDE-Shortcuts=Print\n")

    def run_tool(self):
        done = subprocess.run([FILES / "usr/lib/wisos/program-names"], env={**os.environ, "WISOS_ROOT": str(self.root)}, capture_output=True, text=True)
        self.assertEqual((done.returncode, done.stderr), (0, ""))

    def test_our_name_and_the_rest_unchanged(self):
        self.run_tool()
        text = (self.target / "org.kde.dolphin.desktop").read_text()
        self.assertTrue(text.startswith("[Desktop Entry]\nName=Files\nKeywords=Dolphin;files;folders;\n"), text)
        self.assertNotIn("Name[de]", text)
        self.assertIn("Exec=dolphin %u", text)
        self.assertIn("[Desktop Action new]\nName=New Window", text)
        self.assertEqual((self.source / "org.kde.dolphin.desktop").read_text(), DOLPHIN)
        self.assertEqual([one.name for one in self.target.iterdir() if "missing" in one.name], [])

    def test_hidden(self):
        self.run_tool()
        text = (self.target / "org.kde.konqueror.desktop").read_text()
        self.assertIn("NoDisplay=true", text)
        self.assertNotIn("X-KDE-Shortcuts", text)  # its keys are free for ours
        self.assertIn("Exec=konqueror new", text)

    def test_again_after_a_removal_and_with_the_users_own_file(self):
        self.target.mkdir(parents=True)
        (self.target / "org.kde.konqueror.desktop").write_text("[Desktop Entry]\nName=Mine\n")
        self.run_tool()
        (self.source / "org.kde.dolphin.desktop").unlink()
        self.run_tool()
        self.assertFalse((self.target / "org.kde.dolphin.desktop").exists())
        self.assertIn("Name=Mine", (self.target / "org.kde.konqueror.desktop").read_text())

    def test_no_name_tells_of_kde_or_linux(self):
        for line in (FILES / "usr/share/wisos/program-names.conf").read_text().splitlines():
            if "=" in line and not line.startswith("#"):
                self.assertNotRegex(line.split("=", 1)[1], r"(?i)kde|plasma|debian|linux|gnome")


if __name__ == "__main__":
    unittest.main()
