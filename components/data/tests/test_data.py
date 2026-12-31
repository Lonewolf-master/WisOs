#!/usr/bin/env python3
"""Low-data mode: the right connection is marked, and data is counted once."""
import json
import os
import subprocess
import sys
import tempfile
import unittest
from importlib.machinery import SourceFileLoader
from importlib.util import module_from_spec, spec_from_loader
from pathlib import Path
from types import SimpleNamespace
from unittest import mock

sys.dont_write_bytecode = True
FILES = Path(__file__).resolve().parent.parent / "files"
loader = SourceFileLoader("wisos_data", str(FILES / "usr/bin/wisos-data"))
data = module_from_spec(spec_from_loader("wisos_data", loader))
loader.exec_module(data)


class Data(unittest.TestCase):
    def press(self, mark, answer):
        """Opens the window; answer is what the user presses. Returns the changes."""
        done = []

        def run(command, **_):
            done.append(command)
            text, code = "", 0
            if command[0] == "kdialog":
                code = 0 if answer or "--yesno" not in command else 1
            elif command[-1] == "--active":
                text = ("b:lo:loopback:lo\n" if "UUID,DEVICE" in command else "b:loopback:lo\n")
                text += "a-1:wlan0\n" if "UUID,DEVICE" in command else "a-1:802-11-wireless:Caf\\:e\n"
            elif "connection.metered" in command and "-g" in command:
                text = mark
            return SimpleNamespace(stdout=text, stderr="", returncode=code)
        with mock.patch.object(data.subprocess, "run", run):
            self.assertEqual(data.main(), 0)
        self.shown = " ".join(word for one in done if one[0] == "kdialog" for word in one)
        return [one[1:] for one in done if "modify" in one or "reapply" in one]

    def test_on_and_off(self):
        self.assertEqual(self.press("unknown", True), [["connection", "modify", "a-1", "connection.metered", "yes"], ["device", "reapply", "wlan0"]])
        self.assertIn("Caf:e", self.shown)
        self.assertEqual(self.press("yes", True)[0][-1], "no")

    def test_closing_changes_nothing(self):
        self.assertEqual(self.press("unknown", False), [])

    def test_data_is_counted_once(self):
        card = {"day": [{"rx": 9, "tx": 9}, {"rx": 1_000_000, "tx": 500_000}], "month": [{"rx": 2_000_000_000, "tx": 500_000_000}]}
        text = data.used(json.dumps({"interfaces": [{"name": "wlan0", "traffic": card}, {"name": "waydroid0", "traffic": card}]}))
        self.assertIn("today: 2 MB", text)
        self.assertIn("month: 2.5 GB", text)
        self.assertIn("not known yet", data.used("no database"))

    def test_metered(self):
        with tempfile.TemporaryDirectory() as folder:
            for answer, code in (("u 1", 0), ("u 3", 0), ("u 2", 1), ("u 4", 1), ("", 1)):
                (Path(folder) / "busctl").write_text(f"#!/bin/sh\necho '{answer}'\n")
                (Path(folder) / "busctl").chmod(0o755)
                done = subprocess.run([FILES / "usr/lib/wisos/metered"], check=False, env={"PATH": f"{folder}:{os.environ['PATH']}"})
                self.assertEqual(done.returncode, code, answer)


if __name__ == "__main__":
    unittest.main()
