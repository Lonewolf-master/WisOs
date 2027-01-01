import os
import subprocess
import tempfile
import time
import unittest
from pathlib import Path

TOOL = Path(__file__).resolve().parent.parent / "files/usr/lib/wisos/desktop"


class Desktop(unittest.TestCase):
    def start(self, chosen=None, default="waterline", crashes=0, engine=True):
        with tempfile.TemporaryDirectory() as tmp:
            home = Path(tmp)
            (home / "bin").mkdir()
            for name in ("plasmashell", *(["quickshell"] if engine else [])):
                (home / "bin" / name).write_text(f'#!/bin/sh\necho {name} "$@"\n')
                (home / "bin" / name).chmod(0o755)
            for name in ("bash", "cat", "date", "tail", "sleep"):
                (home / "bin" / name).symlink_to(f"/usr/bin/{name}")
            (home / "waterline.qml").touch()
            (home / "default").write_text(default + "\n")
            if chosen is not None:
                (home / "wisos-desktop").write_text(chosen + "\n")
            (home / "wisos-desktop-starts").write_text(f"{int(time.time())}\n" * crashes)
            env = {"PATH": str(home / "bin"), "HOME": tmp, "XDG_RUNTIME_DIR": tmp, "XDG_CONFIG_HOME": tmp,
                   "WISOS_SHELLS": tmp, "WISOS_DEFAULT_DESKTOP": str(home / "default")}
            return subprocess.run(["/usr/bin/bash", TOOL], env=env, capture_output=True, text=True, timeout=20).stdout.split()[0]

    def test_waterline_is_what_a_new_user_gets(self):
        self.assertEqual(self.start(), "quickshell")

    def test_the_users_choice_wins(self):
        self.assertEqual(self.start(chosen="side"), "plasmashell")
        self.assertEqual(self.start(chosen="waterline", default="side"), "quickshell")

    def test_kde_comes_after_repeated_crashes(self):
        self.assertEqual(self.start(crashes=3), "quickshell")
        self.assertEqual(self.start(crashes=4), "plasmashell")

    def test_kde_comes_when_ours_is_missing_or_the_choice_is_odd(self):
        self.assertEqual(self.start(engine=False), "plasmashell")
        self.assertEqual(self.start(chosen="../../evil"), "plasmashell")


if __name__ == "__main__":
    unittest.main()
