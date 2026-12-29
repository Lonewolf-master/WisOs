import re
import unittest
from pathlib import Path

CONFIG = Path(__file__).resolve().parent.parent / "os/config"


class ImageConfig(unittest.TestCase):
    def packages(self):
        return [line.strip() for f in sorted(CONFIG.glob("package-lists/*.list.chroot"))
                for line in f.read_text().splitlines() if line.strip() and not line.startswith("#")]

    def test_package_names_are_valid_and_unique(self):
        names = self.packages()
        self.assertGreater(len(names), 20)
        self.assertEqual([n for n in names if not re.fullmatch(r"[a-z0-9][a-z0-9+.-]+", n)], [])
        self.assertEqual(len(names), len(set(names)))

    def test_image_contains_what_the_selftest_needs(self):
        needed = {"kde-plasma-desktop", "sddm", "ufw", "apparmor", "network-manager",
                  "calamares", "cryptsetup", "python3", "live-boot", "live-config-systemd"}
        self.assertEqual(needed - set(self.packages()), set())

    def test_scripts_are_executable(self):
        for path in ("hooks/normal/0500-wistos.hook.chroot", "includes.chroot/usr/lib/wistos/selftest"):
            self.assertTrue((CONFIG / path).stat().st_mode & 0o100, path)

    def test_selftest_reports_every_required_check(self):
        import sys
        sys.path.insert(0, str(Path(__file__).parent / "boot"))
        import boot_test
        text = (CONFIG / "includes.chroot/usr/lib/wistos/selftest").read_text()
        self.assertEqual(boot_test.REQUIRED, set(re.findall(r"^check ([a-z-]+) ", text, re.M)))


if __name__ == "__main__":
    unittest.main()
