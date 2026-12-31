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
branding: wisos
"""


class Settings(unittest.TestCase):
    def test_only_the_question_pages_are_replaced(self):
        text = settings.unattended(STOCK)
        steps = [line.strip("- ") for line in text.splitlines() if line.startswith("  - ")]
        self.assertEqual(steps, ["partition", "mount", "unpackfs", "localecfg", "account", "bootloader", "umount", "done"])
        self.assertNotIn("show:", text)
        self.assertIn("branding: wisos", text)
        # First match wins, so the disk stand-in must be found before the real one.
        self.assertIn("modules-search: [ /run/wisos-modules, local,", text)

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
        self.assertEqual(name, "systemd.extra-unit.wisos-test.service")
        self.assertEqual(base64.b64decode(value).decode(), "[Service]\nExecStart=/bin/true\n")



class PowerCuts(unittest.TestCase):
    BEFORE = "WISOS-KEPT 0 0\nWISOS-POWER pass\nWISOS-SAVED 1\nWISOS-SAVED 2\n"

    def judge(self, now, before=BEFORE):
        return install_test.after_cut(before, now)

    def test_everything_saved_is_still_there(self):
        self.assertEqual(self.judge("WISOS-KEPT 2 2\nWISOS-POWER pass\n"), [])
        # One more may have reached the disk before it could be reported.
        self.assertEqual(self.judge("WISOS-KEPT 3 3\nWISOS-POWER pass\n"), [])

    def test_losses_are_noticed(self):
        self.assertTrue(self.judge("WISOS-KEPT 1 1\nWISOS-POWER pass\n"))
        self.assertTrue(self.judge("WISOS-KEPT 2 1\nWISOS-POWER pass\n"))
        self.assertIn("damaged-1", self.judge("WISOS-KEPT 2 2\nWISOS-POWER fail damaged-1\n")[0])
        self.assertTrue(self.judge("GRUB rescue>"))

    def test_only_the_last_seconds_of_unsaved_work_may_be_lost(self):
        typed = "WISOS-TYPED 1\nWISOS-TYPED 30\n"
        now = "WISOS-TYPED-KEPT {}\nWISOS-KEPT 0 0\nWISOS-POWER pass\n"
        self.assertEqual(self.judge(now.format(25), typed), [])
        self.assertTrue(self.judge(now.format(5), typed))
        self.assertTrue(self.judge("WISOS-KEPT 0 0\nWISOS-POWER pass\n", typed))

    def test_a_cut_without_saved_files_proves_nothing(self):
        self.assertTrue(self.judge("WISOS-KEPT 0 0\nWISOS-POWER pass\n", "WISOS-POWER pass\n"))
        self.assertEqual(self.judge("WISOS-KEPT 0 0\nWISOS-POWER pass\n", ""), [])  # before the first cut


if __name__ == "__main__":
    unittest.main()
