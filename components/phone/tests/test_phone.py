#!/usr/bin/env python3
"""The phone screen: the right advice for each state of the phone."""
import sys
import unittest
from importlib.machinery import SourceFileLoader
from importlib.util import module_from_spec, spec_from_loader
from pathlib import Path
from types import SimpleNamespace
from unittest import mock

sys.dont_write_bytecode = True
loader = SourceFileLoader("phone", str(Path(__file__).resolve().parent.parent / "files/usr/bin/wisos-phone-screen"))
tool = module_from_spec(spec_from_loader("phone", loader))
loader.exec_module(tool)
HEAD = "List of devices attached\n"


class Phone(unittest.TestCase):
    def test_advice(self):
        for text, words in (("", "No phone"), ("1A\tunauthorized\n", "tap Allow"), ("1A\toffline\n", "does not answer"),
                            ("1A\tno permissions (udev); see [http]\n", "does not answer")):
            self.assertIn(words, tool.advice(tool.phones(HEAD + text)))
        self.assertIsNone(tool.advice(tool.phones(HEAD + "1A\tunauthorized\n2B\tdevice\n")))

    def use(self, answers, installed=True):
        done = []

        def run(command, **_):
            done.append(command)
            code = 0
            if "--yesno" in command:
                code = 0 if answers.pop(0) else 1
            return SimpleNamespace(stdout=HEAD + "1A\tdevice\n" if command[:2] == ["adb", "devices"] else "", stderr="", returncode=code)
        with mock.patch.object(tool.subprocess, "run", run), mock.patch.object(tool.shutil, "which", lambda name: installed or None):
            tool.main()
        return [command[:2] for command in done]

    def test_the_connection_is_closed_afterwards(self):
        done = self.use([])
        self.assertIn(["scrcpy", "--serial"], done)
        self.assertEqual(done[-1], ["adb", "kill-server"])

    def test_nothing_is_installed_without_a_yes(self):
        self.assertFalse([one for one in self.use([False], installed=False) if one[0] in ("pkexec", "scrcpy")])


if __name__ == "__main__":
    unittest.main()
