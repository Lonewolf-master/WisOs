import sys
import tempfile
import unittest
from importlib.machinery import SourceFileLoader
from importlib.util import module_from_spec, spec_from_loader
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parent.parent
FILES = ROOT / "os/config/includes.chroot"
sys.path.insert(0, str(ROOT / "tests/boot"))
sys.path.insert(0, str(ROOT / "tests/boot/guest"))
import portable_test  # noqa: E402
import settings as test_settings  # noqa: E402

loader = SourceFileLoader("portable", str(FILES / "usr/lib/wisos/portable"))
portable = module_from_spec(spec_from_loader("portable", loader))
sys.dont_write_bytecode = True
loader.exec_module(portable)

# The parts of Debian 13's installer settings that matter here.
SETTINGS = """modules-search: [ local, /usr/lib/calamares/modules ]
oem-setup: false
sequence:
- show:
  - welcome
  - keyboard
  - partition
  - users
  - summary
- exec:
  - partition
  - mount
  - unpackfs
  - locale
  - keyboard
  - users
  - hwclock
  - bootloader-config
  - bootloader
  - umount
- show:
  - finished
branding: wisos
prompt-install: false
dont-chroot: false
"""


def disk(**changes):
    return {"path": "/dev/sdb", "type": "disk", "tran": "usb", "size": 10**12, "vendor": "Samsung ", "model": "T7", "serial": "S1",
            "ro": False, "mountpoints": [None], "fstype": None, "label": None, "children": [], **changes}


class Portable(unittest.TestCase):
    def test_internal_disks_are_never_listed(self):
        inside = [disk(tran=t, path=p) for t, p in (("nvme", "/dev/nvme0n1"), ("sata", "/dev/sda"), (None, "/dev/vda"), ("mmc", "/dev/mmcblk0"))]
        self.assertEqual([d["path"] for d in portable.external([*inside, disk()])], ["/dev/sdb"])

    def test_the_stick_in_use_and_small_disks_cannot_be_chosen(self):
        stick = disk(children=[disk(type="part", mountpoints=["/run/live/medium"])])
        for one in (stick, disk(size=64 * 10**9), disk(ro=True), disk(serial=None), disk(mountpoints=["/"])):
            self.assertTrue(portable.external([one])[0]["why_not"])
        self.assertIsNone(portable.external([disk(size=128 * 10**9)])[0]["why_not"])

    def test_a_disk_that_was_swapped_is_refused(self):
        with mock.patch.object(portable, "disks", lambda: portable.external([disk(serial="OTHER")])):
            self.assertRaises(portable.Problem, portable.chosen, "/dev/sdb", "S1")
        with mock.patch.object(portable, "disks", lambda: portable.external([disk()])):
            self.assertRaises(portable.Problem, portable.chosen, "/dev/sdb", "S1", 5)
            self.assertEqual(portable.chosen("/dev/sdb", "S1", 10**12)["name"], "Samsung T7")

    def test_passwords_every_keyboard_can_type(self):
        portable.check_password("four little words")
        for word in ("short", "ünser gutes wort", "tab\tin the middle"):
            self.assertRaises(portable.Problem, portable.check_password, word)

    def test_the_installer_cannot_touch_the_pc(self):
        text = portable.settings(SETTINGS)
        show, work = text.split("- exec:")
        self.assertNotIn("partition", show.split("sequence:")[1])
        self.assertNotIn("hwclock", text)
        self.assertIn("  - umount\n  - portable-done\n", work)
        self.assertLess(text.index(str(portable.MODULES)), text.index("/usr/lib/calamares"))
        self.assertRaises(portable.Problem, portable.settings, SETTINGS.replace("  - hwclock\n", ""))

    def test_the_starter_never_writes_to_the_pc(self):
        text = (FILES / "usr/share/wisos/portable/modules/bootloader/main.py").read_text()
        self.assertIn("--no-nvram", text)
        text = (FILES / "usr/share/wisos/portable/modules/bootloader-config/main.py").read_text()
        self.assertIn("grub2/update_nvram boolean false", text)
        self.assertIn("GRUB_DISABLE_OS_PROBER=true", text)

    def test_the_steps_have_the_names_the_installer_looks_for(self):
        for step in ("partition", "bootloader-config", "bootloader", "portable-done"):
            text = (FILES / f"usr/share/wisos/portable/modules/{step}/module.desc").read_text()
            self.assertIn(f'name: "{step}"', text)

    def test_the_install_test_uses_the_real_disk_step(self):
        text = test_settings.unattended(portable.settings(SETTINGS), portable=True)
        self.assertRegex(text, r"modules-search: \[ /usr/share/wisos/portable/modules, /run/wisos-modules")
        self.assertRegex(text, r"(?s)- partition\n.*- account\n.*- portable-done\n  - done\n")

    def test_the_search_for_readable_files_finds_them(self):
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "disk"
            with path.open("wb") as file:
                file.write(b"start GRUB")
                file.seek((1 << 24) + 10**7)
                file.write(b"x" * ((1 << 24) - 3) + b"SECRET")
            self.assertEqual(portable_test.contains(path, [b"GRUB", b"SECRET", b"absent"]), {b"GRUB", b"SECRET"})


if __name__ == "__main__":
    unittest.main()
