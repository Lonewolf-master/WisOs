#!/usr/bin/env python3
"""The PC check never promises too much, and the report names nobody."""
import sys
import tempfile
import unittest
from importlib.machinery import SourceFileLoader
from importlib.util import module_from_spec, spec_from_loader
from pathlib import Path
from unittest import mock

sys.dont_write_bytecode = True
BIN = Path(__file__).resolve().parent.parent / "files/usr/bin"


def load(name):
    loader = SourceFileLoader(name.replace("-", "_"), str(BIN / name))
    module = module_from_spec(spec_from_loader(loader.name, loader))
    loader.exec_module(module)
    return module


check, report = load("wisos-check"), load("wisos-report")


class Check(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.system = Path(folder.name)

    def card(self, place, kind, driver=None):
        folder = self.system / "bus/pci/devices" / place
        folder.mkdir(parents=True)
        (folder / "class").write_text(f"0x{kind}00\n")
        if driver:
            (self.system / "drivers" / driver).mkdir(parents=True)
            (folder / "driver").symlink_to(self.system / "drivers" / driver)

    def look(self, **answers):
        with mock.patch.object(check, "output", lambda *words: answers.get(words[0].replace("-", "_"), "")):
            return check.look(self.system)

    def test_nothing_found_is_never_called_working(self):
        found = self.look()
        for name in ("Graphics", "Wi-Fi", "Camera", "Bluetooth", "Fingerprint reader"):
            self.assertEqual(found[name][0], check.UNKNOWN, name)

    def test_wifi(self):
        self.card("1", "0280")
        self.assertEqual(self.look()["Wi-Fi"][0], check.NOT)
        (self.system / "class/net/wlan0/wireless").mkdir(parents=True)
        self.assertEqual(self.look()["Wi-Fi"][0], check.STEP)
        self.assertEqual(self.look(nmcli="Home\nHome\nShop\n")["Wi-Fi"], (check.WORKS, "2 networks found"))

    def test_graphics(self):
        self.card("1", "0300")
        self.assertEqual(self.look()["Graphics"][0], check.PARTLY)
        self.card("2", "0300", "nouveau")
        self.assertEqual(self.look()["Graphics"][0], check.PARTLY)

    def test_a_driver_alone_is_no_proof(self):
        for place in ("class/video4linux/video0", "class/bluetooth/hci0"):
            (self.system / place).mkdir(parents=True)
        found = self.look()
        self.assertEqual({found["Camera"][0], found["Bluetooth"][0]}, {check.UNKNOWN})


class Report(unittest.TestCase):
    def test_nobody_can_be_recognized(self):
        text = ("ada logged in on ada-laptop\nopened /home/ada/My letters/to bob.odt\nfile '/media/ada/STICK/tax.pdf' missing\n"
                "wlan0: connected to Ada's Home, 192.168.1.20, fe80::1a2b:3c4d:5e6f:7a8b, 00:1A:2b:3c:4d:5e\n"
                "disk 1b4e28ba-2fa1-11d2-883f-0016d3cca427 Serial Number: S3Z9NB0K\nmail ada.l@example.org see https://example.org/x?me=1\nssid=Shop")
        words = {"ada": "USER", "ada-laptop": "PC", "Ada's Home": "NETWORK"}
        clean = report.clean(text, words)
        for private in ("ada", "laptop", "letters", "tax", "STICK", "192.168", "fe80", "1a:2b", "1b4e28ba", "S3Z9", "example", "Shop"):
            self.assertNotIn(private.lower(), clean.lower(), clean)
        for useful in ("logged in", "missing", "wlan0", "connected"):
            self.assertIn(useful, clean)

    def test_a_repeated_fault_takes_one_line(self):
        text = report.shorter("[ 1.0] PC a[7]: broken 1\n[ 2.0] PC b[8]: other\n[ 3.0] PC a[7]: broken 2")
        self.assertEqual(text, "[ 1.0] PC a[7]: broken 1  (2 times)\n[ 2.0] PC b[8]: other")

    def test_times_and_versions_stay(self):
        text = "[   12.345678] usb 1-2: error -71 at 10:32:05, kernel 6.12.123, pci 0000:00:1f.3"
        self.assertEqual(report.clean(text, {}), text)


if __name__ == "__main__":
    unittest.main()
