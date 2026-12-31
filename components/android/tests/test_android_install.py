#!/usr/bin/env python3
"""Before an Android app is installed, WisOs says whether it can use the internet."""
import os
import subprocess
import tempfile
import unittest
import zipfile
from pathlib import Path

TOOL = Path(__file__).resolve().parent.parent / "files/usr/bin/wisos-android"


class Install(unittest.TestCase):
    def question(self, asked):
        """What the user is told about an app with this list of wishes. The answer is Cancel."""
        with tempfile.TemporaryDirectory() as folder:
            app, said, stand_in = (Path(folder) / name for name in ("app.apk", "said", "kdialog"))
            with zipfile.ZipFile(app, "w") as file:
                file.writestr("classes.dex" if asked is None else "AndroidManifest.xml", asked or b"")
            stand_in.write_text(f'#!/bin/sh\nprintf "%s\\n" "$@" >>{said}\nexit 1\n')
            stand_in.chmod(0o755)
            subprocess.run([TOOL, "install", app], stdin=subprocess.DEVNULL, capture_output=True, check=False,
                           env={**os.environ, "PATH": f"{folder}:{os.environ['PATH']}"})
            return said.read_text()

    def test_it_says_whether_the_app_can_use_the_internet(self):
        word = "android.permission.INTERNET"
        for asked in (word.encode(), word.encode("utf-16-le")):  # both ways Android writes it
            self.assertIn("may not work without a connection", self.question(b"x" + asked))
        self.assertIn("works without internet", self.question(b"android.permission.CAMERA"))

    def test_other_files_are_refused(self):
        self.assertIn("is not an Android app", self.question(None))


if __name__ == "__main__":
    unittest.main()
