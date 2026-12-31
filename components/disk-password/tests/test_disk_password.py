#!/usr/bin/env python3
"""The disk password on real LUKS2 disks, as small files. Needs cryptsetup, not root."""
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from importlib.machinery import SourceFileLoader
from importlib.util import module_from_spec, spec_from_loader
from pathlib import Path

sys.dont_write_bytecode = True
os.environ["PATH"] += ":/usr/sbin:/sbin"
FILES = Path(__file__).resolve().parent.parent / "files"
loader = SourceFileLoader("disk_password", str(FILES / "usr/lib/wisos/disk-password"))
tool = module_from_spec(spec_from_loader("disk_password", loader))
loader.exec_module(tool)
OLD, NEW = "four Little words-7", "five Other words here 8"


@unittest.skipUnless(shutil.which("cryptsetup"), "cryptsetup is not installed")
class DiskPassword(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.disk = Path(folder.name) / "disk"
        with self.disk.open("wb") as file:
            file.truncate(32 * 1024**2)
        # The cheapest settings: this tests our steps, not how strong LUKS is.
        real = tool.run

        def cheap(*command, keys=()):
            more = ("--pbkdf", "pbkdf2", "--pbkdf-force-iterations", "1000") if command[1] in ("luksFormat", "luksAddKey", "luksChangeKey") else ()
            return real(*command, *more, keys=keys)
        tool.run = cheap
        self.addCleanup(setattr, tool, "run", real)
        tool.must("cryptsetup", "luksFormat", "--batch-mode", "--type", "luks2", "--key-file", "@0", self.disk, keys=[OLD])

    def opens(self, word):
        return tool.slot(self.disk, word) is not None

    def test_change(self):
        tool.change(self.disk, OLD, NEW)
        self.assertTrue(self.opens(NEW))
        self.assertFalse(self.opens(OLD))

    def test_mistakes_change_nothing(self):
        for old, new in (("wrong password 1", NEW), (OLD, "short"), (OLD, "not on every keyboard é"), (OLD, OLD)):
            with self.assertRaises(tool.Problem):
                tool.change(self.disk, old, new)
            self.assertTrue(self.opens(OLD))
        with self.assertRaises(tool.Problem):
            tool.recovery(self.disk, "wrong password 1")
        self.assertEqual(tool.recovery_tokens(self.disk), {})

    def test_a_forgotten_password(self):
        key = tool.recovery(self.disk, OLD)
        self.assertRegex(key, r"^([bcdefghjknprstuvx]{5} ){5}[bcdefghjknprstuvx]{5}$")
        self.assertTrue(self.opens(key.replace(" ", "")))
        tool.change(self.disk, key.upper(), NEW)  # as copied from paper
        self.assertTrue(self.opens(NEW))
        self.assertFalse(self.opens(OLD))
        self.assertTrue(self.opens(key.replace(" ", "")))

    def test_changing_the_password_keeps_the_recovery_key(self):
        key = tool.recovery(self.disk, OLD).replace(" ", "")
        tool.change(self.disk, OLD, NEW)
        tool.change(self.disk, NEW, OLD)
        self.assertTrue(self.opens(key))
        self.assertEqual(len(tool.header(self.disk)["keyslots"]), 2)

    def test_a_new_recovery_key_replaces_the_old_one(self):
        first = tool.recovery(self.disk, OLD).replace(" ", "")
        for word in (OLD, None):  # also when only the older key is known
            second = tool.recovery(self.disk, word or first).replace(" ", "")
            self.assertFalse(self.opens(first))
            self.assertTrue(self.opens(second) and self.opens(OLD))
            self.assertEqual(len(tool.recovery_tokens(self.disk)), 1)
            self.assertEqual(len(tool.header(self.disk)["keyslots"]), 2)
            first = second

    def test_owner(self):
        file = self.disk.with_name("wisos") / "owner"
        tool.owner("  Ada  +237 600 000 000 ", file)
        self.assertEqual(file.read_text(), "Ada +237 600 000 000\n")
        for bad in ('x"; y', "a|b", "a\\b", "a&b", "x" * 61):
            with self.assertRaises(tool.Problem):
                tool.owner(bad, file)
        tool.owner("", file)
        self.assertEqual(file.read_text(), "")


class StartScreen(unittest.TestCase):
    def test_the_start_screen_has_the_place_for_the_name(self):
        screen = FILES.parents[1] / "desktop/files/usr/share/plymouth/themes/wisos/wisos.script"
        hook = (FILES / "etc/initramfs-tools/hooks/wisos-owner").read_text()
        self.assertEqual(screen.read_text().count('\nfinder = "";\n'), 1)
        self.assertIn("finder = ", hook)
        self.assertEqual(subprocess.run([FILES / "etc/initramfs-tools/hooks/wisos-owner", "prereqs"], capture_output=True, text=True,
                                        check=True).stdout, "plymouth\n")


if __name__ == "__main__":
    unittest.main()
