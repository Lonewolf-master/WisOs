#!/usr/bin/env python3
"""The first-start choices must never leave a screen the user cannot read."""
import importlib.machinery
import importlib.util
import json
import subprocess
import sys
import unittest
from pathlib import Path
from types import SimpleNamespace
from unittest import mock

sys.dont_write_bytecode = True
PATH = Path(__file__).resolve().parent.parent / "os/config/includes.chroot/usr/bin/wistos-welcome"
loader = importlib.machinery.SourceFileLoader("welcome", str(PATH))
welcome = importlib.util.module_from_spec(importlib.util.spec_from_loader("welcome", loader))
loader.exec_module(welcome)

OUTPUTS = json.dumps({"outputs": [{"name": "eDP-1", "enabled": True, "connected": True, "scale": 1.0},
                                  {"name": "HDMI-1", "enabled": False, "connected": True, "scale": 1.0}]})


class Welcome(unittest.TestCase):
    def answer(self, choose, first, second=0):
        """Runs one page with these answers and returns the commands it ran."""
        commands = []

        def run(command, **_):
            commands.append(command)
            text, code = "", 0
            if command[:2] == ["kscreen-doctor", "-j"]:
                text = OUTPUTS
            elif "--yesno" in command:
                if second is None:
                    raise subprocess.TimeoutExpired(command, 1)
                code = second
            elif command[0] == "kdialog":
                text, code = first or "", 0 if first is not None else 1
            return SimpleNamespace(stdout=text, returncode=code)

        with mock.patch.object(welcome.subprocess, "run", lambda command, **o: run(list(command), **o)):
            choose()
        return [" ".join(c) for c in commands if c[0] in ("kscreen-doctor", "kwriteconfig6") and "-j" not in c]

    def test_size_is_kept_when_confirmed(self):
        self.assertEqual(self.answer(welcome.choose_size, "1.5"), ["kscreen-doctor output.eDP-1.scale.1.5"])

    def test_size_goes_back_when_refused_or_not_answered(self):
        for second in (1, None):
            self.assertEqual(self.answer(welcome.choose_size, "2", second)[-1], "kscreen-doctor output.eDP-1.scale.1.0")

    def test_closing_a_window_changes_nothing(self):
        self.assertEqual(self.answer(welcome.choose_size, None), [])
        self.assertEqual(self.answer(welcome.choose_privacy, None), [])

    def test_privacy_answers_are_saved(self):
        saved = " | ".join(self.answer(welcome.choose_privacy, "copied"))
        self.assertIn("UseRecent false", saved)
        self.assertIn("what-to-remember 2", saved)
        self.assertIn("KeepClipboardContents true", saved)


if __name__ == "__main__":
    unittest.main()
