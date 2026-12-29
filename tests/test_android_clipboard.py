#!/usr/bin/env python3
"""Android may see the clipboard only while the user's switch is on."""
import os
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "os/config/includes.chroot/usr/local/lib/python3.13/dist-packages"))
import pyclip


class Clipboard(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.switch = Path(folder.name) / "wistos/android-clipboard"
        self.switch.parent.mkdir()
        self.klipper = mock.Mock(return_value="from the PC")
        for patch in (mock.patch.dict(os.environ, XDG_CONFIG_HOME=folder.name),
                      mock.patch.object(pyclip, "_klipper", self.klipper)):
            patch.start()
            self.addCleanup(patch.stop)

    def test_off_at_first_and_the_clipboard_is_not_even_read(self):
        self.assertEqual(pyclip.paste(), "")
        pyclip.copy("from Android")
        self.klipper.assert_not_called()

    def test_on_works_both_ways(self):
        self.switch.touch()
        self.assertEqual(pyclip.paste(), "from the PC")
        pyclip.copy("from Android")
        self.klipper.assert_called_with("setClipboardContents", "from Android")

    def test_turning_it_off_works_at_once(self):
        self.switch.touch()
        pyclip.paste()
        self.switch.unlink()
        self.assertEqual(pyclip.paste(), "")

    def test_very_long_text_is_cut(self):
        self.switch.touch()
        self.klipper.return_value = "x" * (pyclip.LIMIT + 5)
        self.assertEqual(len(pyclip.paste()), pyclip.LIMIT)


if __name__ == "__main__":
    unittest.main()
