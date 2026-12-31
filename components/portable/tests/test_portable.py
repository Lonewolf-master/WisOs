import re
import subprocess
import sys
import tempfile
import unittest
from importlib.machinery import SourceFileLoader
from importlib.util import module_from_spec, spec_from_loader
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parents[3]
FILES = ROOT / "components/portable/files"
sys.path.insert(0, str(ROOT / "tests/boot"))
sys.path.insert(0, str(ROOT / "tests/boot/guest"))
import portable_test  # noqa: E402
import settings as test_settings  # noqa: E402

loader = SourceFileLoader("portable", str(FILES / "usr/lib/wisos/portable"))
portable = module_from_spec(spec_from_loader("portable", loader))
sys.dont_write_bytecode = True
loader.exec_module(portable)
OUTSIDE = portable.outside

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
    return {"path": "/dev/sdb", "name": "sdb", "type": "disk", "size": 10**12, "vendor": "Samsung ", "model": "T7",
            "ro": False, "mountpoints": [None], "fstype": None, "label": None, "children": [], **changes}


class Portable(unittest.TestCase):
    def setUp(self):
        for name, stand_in in (("outside", lambda name: name == "sdb"), ("plugged", lambda name: "7")):
            patch = mock.patch.object(portable, name, stand_in)
            patch.start()
            self.addCleanup(patch.stop)

    def test_internal_disks_are_never_listed(self):
        inside = [disk(name=n, path=f"/dev/{n}") for n in ("nvme0n1", "sda", "vda", "mmcblk0")]
        self.assertEqual([d["path"] for d in portable.external([*inside, disk()])], ["/dev/sdb"])

    def test_every_kind_of_case_is_found_and_no_internal_disk(self):
        with tempfile.TemporaryDirectory() as folder:
            system = Path(folder).resolve()
            pci = "devices/pci0000:00"
            for name, place, port in (
                    ("sdb", f"{pci}/0000:00:14.0/usb2/2-1/2-1:1.0/host6/target6:0:0/6:0:0:0/block/sdb", None),
                    ("nvme1n1", f"{pci}/0000:00:07.0/0000:03:00.0/nvme/nvme1/nvme1n1", "removable"),
                    ("nvme0n1", f"{pci}/0000:00:06.0/0000:01:00.0/nvme/nvme0/nvme0n1", "fixed"),
                    ("sda", f"{pci}/0000:00:17.0/ata1/host0/target0:0:0/0:0:0:0/block/sda", None),
                    ("sr0", f"{pci}/0000:00:17.0/ata2/host1/target1:0:0/1:0:0:0/block/sr0", "own")):
                (system / place).mkdir(parents=True)
                (system / place / "removable").write_text("1\n" if port == "own" else "0\n")
                if port in ("removable", "fixed"):
                    (system / place).parents[2].joinpath("removable").write_text(port + "\n")
                (system / "class/block").mkdir(parents=True, exist_ok=True)
                (system / "class/block" / name).symlink_to(system / place)
            self.assertEqual([n for n in ("sdb", "nvme1n1", "nvme0n1", "sda", "sr0") if OUTSIDE(n, system)], ["sdb", "nvme1n1"])

    def test_the_stick_in_use_and_small_disks_cannot_be_chosen(self):
        stick = disk(children=[disk(type="part", mountpoints=["/run/live/medium"])])
        for one in (stick, disk(size=64 * 10**9), disk(ro=True), disk(mountpoints=["/"])):
            self.assertTrue(portable.external([one])[0]["why_not"])
        self.assertIsNone(portable.external([disk(size=128 * 10**9)])[0]["why_not"])

    def test_a_disk_that_was_swapped_is_refused(self):
        with mock.patch.object(portable, "plugged", lambda name: "8"), mock.patch.object(portable, "disks", lambda: portable.external([disk()])):
            self.assertRaises(portable.Problem, portable.chosen, "/dev/sdb", "7")
        with mock.patch.object(portable, "disks", lambda: portable.external([disk()])):
            self.assertRaises(portable.Problem, portable.chosen, "/dev/sdb", "7", 5)
            self.assertEqual(portable.chosen("/dev/sdb", "7", 10**12)["name"], "Samsung T7")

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
        self.assertIn("  - portable-repair\n  - bootloader-config\n", work)
        self.assertLess(text.index(str(portable.MODULES)), text.index("/usr/lib/calamares"))
        self.assertRaises(portable.Problem, portable.settings, SETTINGS.replace("  - hwclock\n", ""))

    def test_room_for_a_second_system_and_recovery(self):
        names = re.findall(r"name=(\S+)", portable.LAYOUT)
        self.assertEqual(names, ["WisOs-start", "WisOs-kernel-amd64", "WisOs-kernel-arm64", "WisOs-recovery", "WisOs"])
        # The start parts are not for the user: the file manager must not offer them.
        rule = (FILES / "usr/lib/udev/rules.d/61-wisos-portable.rules").read_text()
        self.assertTrue(all(name in rule for name in names))

    def test_each_processor_uses_its_own_kernel_part(self):
        names = re.findall(r"name=(\S+)", portable.LAYOUT)
        for arch, _, _, number in portable.PROCESSORS.values():
            self.assertEqual(names[number - 1], f"WisOs-kernel-{arch}")

    def test_the_starter_never_writes_to_the_pc(self):
        text = (FILES / "usr/share/wisos/portable/modules/bootloader/main.py").read_text()
        self.assertIn("--no-nvram", text)
        text = (FILES / "usr/share/wisos/portable/modules/bootloader-config/main.py").read_text()
        self.assertIn("grub-efi-{0} grub2/update_nvram boolean false", text)
        self.assertIn("GRUB_DISABLE_OS_PROBER=true", text)

    def test_the_steps_have_the_names_the_installer_looks_for(self):
        for step in ("partition", "bootloader-config", "bootloader", "portable-done"):
            text = (FILES / f"usr/share/wisos/portable/modules/{step}/module.desc").read_text()
            self.assertIn(f'name: "{step}"', text)

    def test_the_install_test_uses_the_real_disk_step(self):
        text = test_settings.unattended(portable.settings(SETTINGS), portable=True)
        self.assertRegex(text, r"modules-search: \[ /usr/share/wisos/portable/modules, /run/wisos-modules")
        self.assertRegex(text, r"(?s)- partition\n.*- account\n.*- portable-done\n  - done\n")

    def test_the_warning_watches_the_right_disk(self):
        loader = SourceFileLoader("unplugged", str(FILES / "usr/lib/wisos/unplugged"))
        unplugged = module_from_spec(spec_from_loader("unplugged", loader))
        loader.exec_module(unplugged)
        with tempfile.TemporaryDirectory() as folder:
            system = Path(folder)
            for place in ("sdb/sdb5", "dm-0/slaves", "dm-1/slaves"):
                (system / place).mkdir(parents=True)
            (system / "sdb/sdb5/partition").write_text("5\n")
            (system / "sdb/diskseq").write_text("9\n")
            (system / "dm-0/slaves/sdb5").symlink_to(system / "sdb/sdb5")  # the encrypted part
            (system / "dm-1/slaves/dm-0").symlink_to(system / "dm-0")  # the volume in it
            disk = unplugged.disk_under("/dev/dm-1", system)
            self.assertEqual(disk, (system / "sdb").resolve())
            self.assertTrue(unplugged.still_there(disk / "diskseq", b"9\n"))
            self.assertFalse(unplugged.still_there(disk / "diskseq", b"8\n"))  # another disk with the same name
            self.assertFalse(unplugged.still_there(system / "sdc/diskseq", b"9\n"))

    def test_a_wisos_ssd_is_recognized(self):
        parts = [disk(type="part", label=label, fstype=kind) for label, kind in (("WISOS-START", "vfat"), ("WisOs", "crypto_LUKS"))]
        self.assertTrue(portable.external([disk(children=parts)])[0]["wisos"])
        self.assertFalse(portable.external([disk(children=parts[:1])])[0]["wisos"])

    def test_room_for_the_second_system(self):
        gib = 2**30
        self.assertEqual(portable.room(114 * gib, 90 * gib), 40 * gib)
        self.assertEqual(portable.room(900 * gib, 500 * gib), 80 * gib)
        self.assertRaises(portable.Problem, portable.room, 114 * gib, 45 * gib)

    def test_both_processors_find_their_own_starter_file(self):
        with tempfile.TemporaryDirectory() as folder:
            file = Path(folder) / "grub.cfg"

            def update(arch, text):  # an update of the starter writes the file anew
                if text:
                    file.write_text(text)
                subprocess.run([FILES / "usr/lib/wisos/starter-choice", folder, arch], check=True)
            update("amd64", "for amd64")
            update("arm64", "for arm64")
            update("amd64", "for amd64, newer")
            update("amd64", None)
            self.assertEqual((Path(folder) / "grub-amd64.cfg").read_text(), "for amd64, newer")
            self.assertEqual((Path(folder) / "grub-arm64.cfg").read_text(), "for arm64")
            self.assertIn('"$grub_cpu" = "arm64"', file.read_text())
            self.assertEqual(len(list(Path(folder).iterdir())), 3)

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
