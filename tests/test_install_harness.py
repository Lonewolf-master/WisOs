"""Check the parts of the install test that do not need a full image."""
import base64
import sys
import unittest
from pathlib import Path

HERE = Path(__file__).parent
sys.path[:0] = [str(HERE / "boot"), str(HERE / "boot/guest")]
import install_test
import settings

# The step list Debian ships, shortened.
STOCK = """---
modules-search: [ local, /usr/lib/calamares/modules ]
sequence:
- show:
  - welcome
  - partition
  - users
- exec:
  - partition
  - mount
  - unpackfs
  - locale
  - keyboard
  - localecfg
  - users
  - bootloader
  - umount
- show:
  - finished
branding: wistos
"""


class Settings(unittest.TestCase):
    def test_only_the_question_pages_are_replaced(self):
        text = settings.unattended(STOCK)
        steps = [line.strip("- ") for line in text.splitlines() if line.startswith("  - ")]
        self.assertEqual(steps, ["partition", "mount", "unpackfs", "localecfg", "account", "bootloader", "umount", "done"])
        self.assertNotIn("show:", text)
        self.assertIn("branding: wistos", text)
        # First match wins, so the disk stand-in must be found before the real one.
        self.assertIn("modules-search: [ /run/wistos-modules, local,", text)

    def test_stand_ins_can_be_loaded(self):
        """Calamares skips a module whose folder and name differ."""
        copied = (HERE / "boot/guest/install.sh").read_text()
        for name in ("partition", "account", "done"):
            desc = (HERE / "boot/guest" / name / "module.desc").read_text()
            self.assertIn(f'name: "{name}"', desc)
            self.assertIn(f'"$here/{name}"', copied)

    def test_unknown_layout_is_refused(self):
        with self.assertRaises(ValueError):
            settings.unattended(STOCK.replace("  - unpackfs\n", ""))


class Units(unittest.TestCase):
    def test_unit_survives_the_trip_into_the_vm(self):
        options = install_test.start_unit("[Service]\nExecStart=/bin/true\n")
        self.assertEqual(options[0], "-smbios")
        name, value = options[1].split("credential.binary:")[1].split("=", 1)
        self.assertEqual(name, "systemd.extra-unit.wistos-test.service")
        self.assertEqual(base64.b64decode(value).decode(), "[Service]\nExecStart=/bin/true\n")


if __name__ == "__main__":
    unittest.main()
