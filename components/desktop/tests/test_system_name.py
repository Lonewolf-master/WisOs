#!/usr/bin/env python3
"""The system calls itself WisOs, in a pretend system."""
import os
import subprocess
import tempfile
import unittest
from pathlib import Path

FILES = Path(__file__).resolve().parent.parent / "files"
RELEASE = '''PRETTY_NAME="Debian GNU/Linux 13 (trixie)"
NAME="Debian GNU/Linux"
VERSION_ID="13"
VERSION_CODENAME=trixie
ID=debian
HOME_URL="https://www.debian.org/"
BUG_REPORT_URL="https://bugs.debian.org/"
'''
MENU = r"""#! /bin/sh
cat <<'END'
menuentry 'WisOs GNU/Linux' --class wisos $menuentry_id_option 'gnulinux-simple-1' {
	echo	'Loading Linux 6.12.1-amd64 ...'
	linux	/boot/vmlinuz-6.12.1-amd64 root=UUID=1 ro quiet splash
	echo	'Loading initial ramdisk ...'
	initrd	/boot/initrd.img-6.12.1-amd64
}
submenu 'Advanced options for WisOs GNU/Linux' $menuentry_id_option 'gnulinux-advanced-1' {
	menuentry 'WisOs GNU/Linux, with Linux 6.12.1-amd64 (recovery mode)' --class wisos {
	}
}
END
"""


class SystemName(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name)
        (self.root / "usr/lib").mkdir(parents=True)
        (self.root / "etc/grub.d").mkdir(parents=True)
        self.release = self.root / "usr/lib/os-release"
        self.release.write_text(RELEASE)
        (self.root / "etc/issue").write_text("Debian GNU/Linux 13 \\n \\l\n\n")
        self.linux = self.root / "etc/grub.d/10_linux"
        self.linux.write_text(MENU)
        self.linux.chmod(0o755)
        self.ours = self.root / "etc/grub.d/10_wisos"
        self.ours.write_bytes((FILES / "etc/grub.d/10_wisos").read_bytes())

    def name(self):
        subprocess.run([FILES / "usr/lib/wisos/system-name"], env={**os.environ, "WISOS_ROOT": str(self.root)}, check=True)

    def menu(self):
        return subprocess.run(["sh", self.ours], env={**os.environ, "WISOS_GRUB_LINUX": str(self.linux)}, capture_output=True, text=True)

    def test_name_but_not_what_updates_go_by(self):
        self.name()
        self.assertEqual(self.release.read_text(), 'PRETTY_NAME="WisOs"\nNAME="WisOs"\nVERSION_ID="13"\nVERSION_CODENAME=trixie\nID=debian\n')
        self.assertEqual((self.root / "etc/issue").read_text(), "WisOs \\n \\l\n\n")

    def test_a_copy_of_the_image_builder_becomes_a_link_again(self):
        """live-build copies the file to /etc: two full builds stopped because that one kept Debian's name."""
        link = self.root / "etc/os-release"
        link.write_text(RELEASE + 'IMAGE_ID="live"\n')
        for _ in range(2):
            self.name()
            self.assertEqual(os.readlink(link), "../usr/lib/os-release")
            self.assertIn('PRETTY_NAME="WisOs"', link.read_text())

    def test_an_update_brings_the_old_name_back(self):
        self.name()
        self.release.write_text(RELEASE.replace("13", "14"))
        (self.root / "etc/issue").write_text("Welcome to the PC of Ada\n")
        self.name()
        self.assertIn('NAME="WisOs"\nVERSION_ID="14"', self.release.read_text())
        self.assertEqual((self.root / "etc/issue").read_text(), "Welcome to the PC of Ada\n")

    def test_boot_menu(self):
        self.assertEqual(self.menu().stdout, "", "the entries must not come twice")
        self.name()
        menu = self.menu().stdout
        self.assertIn("menuentry 'WisOs' --class wisos $menuentry_id_option 'gnulinux-simple-1' {", menu)
        self.assertIn("submenu 'Advanced options for WisOs' ", menu)
        self.assertIn("'WisOs, core 6.12.1-amd64 (recovery mode)'", menu)
        self.assertIn("\tlinux\t/boot/vmlinuz-6.12.1-amd64 root=UUID=1 ro quiet splash\n", menu)
        self.assertNotIn("Loading", menu)

    def test_a_failure_keeps_the_old_menu(self):
        self.name()
        self.linux.write_text("#! /bin/sh\necho half\nexit 1\n")
        done = self.menu()
        self.assertNotEqual(done.returncode, 0)
        self.assertEqual(done.stdout, "")


if __name__ == "__main__":
    unittest.main()
