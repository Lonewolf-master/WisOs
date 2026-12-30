"""The first question of the installer opens the right program, or none."""
import subprocess
import tempfile
import unittest
from pathlib import Path

FILES = Path(__file__).resolve().parent.parent / "files"


class Install(unittest.TestCase):
    def choose(self, answer, live=True):
        """What is opened when the user gives this answer. None closes the window."""
        with tempfile.TemporaryDirectory() as folder:
            programs = Path(folder)
            for name, does in (("kdialog", "exit 1" if answer is None else f"echo {answer}"),
                               ("calamares-install-debian", "echo PC"), ("wisos-portable", "echo SSD")):
                (programs / name).write_text(f"#!/bin/sh\n{does}\n")
                (programs / name).chmod(0o755)
            return subprocess.run([FILES / "usr/bin/wisos-install"], capture_output=True, text=True, check=False,
                                  env={"PATH": f"{folder}:/usr/bin:/bin", "WISOS_LIVE": folder if live else "/nowhere"}).stdout.strip()

    def test_each_answer_opens_its_own_program(self):
        self.assertEqual(self.choose("pc"), "PC")
        self.assertEqual(self.choose("ssd"), "SSD")

    def test_closing_the_window_changes_nothing(self):
        self.assertEqual(self.choose(None), "")

    def test_only_from_the_stick(self):
        self.assertNotIn(self.choose("pc", live=False), ("PC", "SSD"))

    def test_the_stick_never_locks_or_sleeps(self):
        with tempfile.TemporaryDirectory() as folder:
            subprocess.run([FILES / "usr/lib/wisos/stick", folder], check=True)
            self.assertIn("Autolock=false", (Path(folder) / "kscreenlockerrc").read_text())
            self.assertEqual((Path(folder) / "powerdevilrc").read_text().count("AutoSuspendAction=0"), 3)
        service = (FILES / "etc/systemd/system/wisos-installer-features.service").read_text()
        self.assertIn("ConditionPathExists=/run/live/medium", service)  # not on an installed WisOs

    def test_the_icon_opens_the_question(self):
        self.assertIn("\nExec=wisos-install\n", (FILES / "usr/share/applications/calamares-install-debian.desktop").read_text())


if __name__ == "__main__":
    unittest.main()
