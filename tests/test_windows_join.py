#!/usr/bin/env python3
"""Opening a second Windows program beside the first."""
import importlib.util
import sys
import unittest
from pathlib import Path

sys.dont_write_bytecode = True  # no cache files in the image folder
FILE = Path(__file__).resolve().parent.parent / "os/config/includes.chroot/usr/share/wisos/windows/join.py"
spec = importlib.util.spec_from_file_location("join", FILE)
join = importlib.util.module_from_spec(spec)
spec.loader.exec_module(join)


class Request(unittest.TestCase):
    def test_a_store_program_uses_the_starter_and_not_explorer(self):
        asked = join.request("", "Microsoft.WindowsCalculator_8wekyb3d8bbwe!App", None, None)
        self.assertTrue(asked["program"].endswith("wscript.exe"))
        self.assertTrue(asked["arguments"].endswith("launch_uwp.vbs Microsoft.WindowsCalculator_8wekyb3d8bbwe!App"))

    def test_a_store_name_cannot_carry_more_words(self):
        for name in ("App!App /x", 'a!b" & calc', "no-mark", "a!b\nc"):
            with self.assertRaises(ValueError):
                join.request("", name, None, None)

    def test_an_ordinary_program_keeps_its_words_and_file(self):
        asked = join.request(r"C:\a b\x.exe", None, "/n", r"\\tsclient\home\my file.txt")
        self.assertEqual(asked, {"program": r"C:\a b\x.exe", "arguments": r'/n "\\tsclient\home\my file.txt"'})

    def test_a_file_of_the_user_is_started_from_inside_the_sign_in(self):
        asked = join.request(r"\\tsclient\home\my app.exe", None, None, None)
        self.assertTrue(asked["program"].endswith("cmd.exe"))
        self.assertIn(r'"\\tsclient\home\my app.exe"', asked["arguments"])


if __name__ == "__main__":
    unittest.main()
