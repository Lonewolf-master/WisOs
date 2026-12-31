#!/usr/bin/env python3
"""What can be checked about the guest without a real system. The self-test does the rest."""
import subprocess
import unittest
from pathlib import Path

FILES = Path(__file__).resolve().parent.parent / "files"


class Guest(unittest.TestCase):
    def test_wrong_words_change_nothing(self):
        done = subprocess.run([FILES / "usr/lib/wisos/guest", "x"], capture_output=True, text=True, check=False)
        self.assertEqual(done.returncode, 2)
        self.assertIn("guest on | off", done.stderr)

    def test_the_next_guest_never_meets_the_last_one(self):
        self.assertIn("UserStopDelaySec=0", (FILES / "etc/systemd/logind.conf.d/wisos.conf").read_text())
        text = (FILES / "usr/lib/wisos/guest").read_text()
        self.assertLess(text.index("    fresh)\n        forget"), text.index("mount -t tmpfs"))


if __name__ == "__main__":
    unittest.main()
