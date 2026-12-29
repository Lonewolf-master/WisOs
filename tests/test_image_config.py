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
        for path in ("hooks/normal/0500-wistos.hook.chroot", "includes.chroot/usr/lib/wistos/selftest",
                     "includes.chroot/usr/bin/wistos-style", "includes.chroot/usr/bin/wistos-android",
                     "includes.chroot/usr/lib/wistos/android-setup", "includes.chroot/usr/lib/wistos/android-download"):
            self.assertTrue((CONFIG / path).stat().st_mode & 0o100, path)

    def test_style_files_agree(self):
        import json
        share = CONFIG / "includes.chroot/usr/share"
        style = share / "plasma/look-and-feel/org.wistos.desktop"
        for name, folder in (("org.wistos.desktop", style), *((i, style.parent / i) for i in ("org.wistos.centred", "org.wistos.dock", "org.wistos.wistos")), ("WistOS", share / "wallpapers/WistOS")):
            self.assertEqual(json.loads((folder / "metadata.json").read_text())["KPlugin"]["Id"], name)
        self.assertIn("LookAndFeelPackage=org.wistos.desktop", (share / "wistos/xdg/kdeglobals").read_text())
        for folder, spacers in ((style, 0), (style.parent / "org.wistos.centred", 2)):
            layout = (folder / "contents/layouts/org.kde.plasma.desktop-layout.js").read_text()
            self.assertIn("wistos-start", layout)
            self.assertEqual(layout.count("\naddSpacer();"), spacers)
        self.assertTrue((share / "icons/hicolor/scalable/apps/wistos-start.svg").is_file())
        self.assertTrue(list((share / "wallpapers/WistOS/contents/images").glob("*x*.png")))

    def test_island_is_in_every_style_and_stays_offline(self):
        import json
        share = CONFIG / "includes.chroot/usr/share/plasma"
        island = share / "plasmoids/org.wistos.island"
        self.assertEqual(json.loads((island / "metadata.json").read_text())["KPlugin"]["Id"], island.name)
        for layout in (share / "look-and-feel").glob("org.wistos.*/contents/layouts/*.js"):
            self.assertEqual(layout.read_text().count('addWidget("org.wistos.island")'), 1, layout)
        dock = (share / "look-and-feel/org.wistos.dock/contents/layouts/org.kde.plasma.desktop-layout.js").read_text()
        self.assertIn('island.writeConfig("floating", false)', dock)  # its menu bar is already at the top
        for source in island.rglob("*.qml"):
            self.assertNotRegex(source.read_text(), r"XMLHttpRequest|https?://|executable|Qt\.openUrl", source)

    def test_window_button_order_is_where_kde_reads_it(self):
        # KDE ignores the button order in "defaults"; it only reads "layouts/defaults".
        for style in (CONFIG / "includes.chroot/usr/share/plasma/look-and-feel").glob("org.wistos.*"):
            self.assertNotIn("ButtonsOn", (style / "contents/defaults").read_text(), style.name)
            order = (style / "contents/layouts/defaults").read_text()
            left = "XIA" if style.name == "org.wistos.dock" else "M"
            self.assertIn(f"[kwinrc][org.kde.kdecoration2]\nButtonsOnLeft={left}\nButtonsOnRight=", order)

    def test_build_keeps_its_own_version(self):
        # /etc/os-release also defines VERSION, so it must only be read in a subshell.
        build = (CONFIG.parent / "build.sh").read_text()
        self.assertNotRegex(build, r"(?m)^\s*(\.|source) /etc/os-release")

    def test_installer_limits_match_the_hardware_check(self):
        import json
        features = json.loads((CONFIG.parent.parent / "components/hwcheck/features.json").read_text())["features"]
        system = next(f for f in features if f["id"] == "os")
        welcome = (CONFIG / "includes.chroot/etc/calamares/modules/welcome.conf").read_text()
        self.assertEqual(float(re.search(r"requiredRam: (\S+)", welcome).group(1)), system["ram"])
        self.assertEqual(float(re.search(r"requiredStorage: (\S+)", welcome).group(1)), system["disk"])

    def test_boot_loaders_are_on_the_iso_for_offline_installs(self):
        lists = [f.read_text().split() for f in CONFIG.glob("package-lists/installer-*.list.binary")]
        # These two refuse to be installed together, so one list cannot hold both.
        self.assertFalse([names for names in lists if {"grub-efi", "grub-pc"} <= set(names)])
        names = sum(lists, [])
        self.assertLessEqual({"grub-efi", "grub-pc", "cryptsetup-initramfs", "keyutils"}, set(names))

    def test_every_style_is_offered_everywhere(self):
        share = CONFIG / "includes.chroot/usr/share"
        styles = {"classic", "centred", "dock", "side"}
        modules = CONFIG / "includes.chroot/etc/calamares/modules"
        self.assertEqual(set(re.findall(r"- id: (\w+)", (modules / "style.conf").read_text())), styles)
        self.assertEqual(set(re.findall(r"--default (\w+)", (modules / "setstyle.conf").read_text())), styles)
        self.assertEqual({p.stem for p in (share / "wistos/styles").glob("*.png")}, styles)
        self.assertEqual(len(list((share / "plasma/look-and-feel").glob("org.wistos.*"))), len(styles))

    def test_installer_can_save_each_style(self):
        import os
        import subprocess
        import tempfile
        tool = CONFIG / "includes.chroot/usr/bin/wistos-style"
        with tempfile.NamedTemporaryFile("r") as f:
            env = {**os.environ, "WISTOS_DEFAULTS": f.name}
            for style, package in (("classic", "desktop"), ("centred", "centred"), ("dock", "dock"), ("side", "wistos")):
                subprocess.run([tool, "--default", style], env=env, check=True)
                self.assertIn(f"LookAndFeelPackage=org.wistos.{package}\n", Path(f.name).read_text())
            before = Path(f.name).read_text()
            self.assertNotEqual(subprocess.run([tool, "--default", "bad"], env=env, capture_output=True).returncode, 0)
            self.assertEqual(Path(f.name).read_text(), before)

    def test_android_is_locked_until_the_hardware_check_passes(self):
        hook = (CONFIG / "hooks/normal/0500-wistos.hook.chroot").read_text()
        self.assertIn("systemctl mask waydroid-container.service", hook)
        setup = (CONFIG / "includes.chroot/usr/lib/wistos/android-setup").read_text()
        self.assertLess(setup.index("\nwistos-hwcheck"), setup.index("systemctl unmask"))
        self.assertNotRegex(setup, r"ufw (disable|default|reset)")
        self.assertNotIn("android-images.json", (CONFIG.parent / "build.sh").read_text())  # never shipped in the ISO
        for entry in (CONFIG / "includes.chroot/usr/local/share/applications").glob("*.desktop"):
            self.assertRegex(entry.read_text(), r"(?m)^Exec=wistos-android", entry.name)

    def test_android_command_refuses_a_file_that_is_not_an_app(self):
        import subprocess
        tool = CONFIG / "includes.chroot/usr/bin/wistos-android"
        for args in (["install", str(tool)], ["install", "/missing.apk"], ["remove"], ["bad"]):
            shell = " ".join([str(tool), *args])
            result = subprocess.run(["script", "-qec", shell, "/dev/null"], capture_output=True, timeout=20)
            self.assertNotEqual(result.returncode, 0, args)

    def test_menu_entries_start_programs_that_exist(self):
        for folder in ("usr/share/applications", "usr/local/share/applications", "etc/xdg/autostart"):
            for entry in (CONFIG / "includes.chroot" / folder).glob("wistos-*.desktop"):
                program = re.search(r"(?m)^Exec=(\S+)", entry.read_text()).group(1)
                self.assertTrue((CONFIG / "includes.chroot/usr/bin" / program).stat().st_mode & 0o100, entry.name)

    def test_phone_help_appears_when_no_phone_is_connected(self):
        import os
        import subprocess
        import tempfile
        tool = CONFIG / "includes.chroot/usr/bin/wistos-phone"
        with tempfile.TemporaryDirectory() as tmp:
            adb = Path(tmp) / "adb"
            adb.write_text('#!/bin/sh\nprintf "List of devices attached\\n$STATE"\n')
            adb.chmod(0o755)
            for state, expected in (("", "USB debugging"), ("abc\\tunauthorized\\n", "tap Allow, then")):
                env = {**os.environ, "PATH": f"{tmp}:{os.environ['PATH']}", "STATE": state}
                result = subprocess.run(["script", "-qec", str(tool), "/dev/null"], env=env, capture_output=True, text=True, timeout=20)
                self.assertEqual(result.returncode, 1)
                self.assertIn(expected, result.stdout)

    def test_no_install_test_code_ships_in_the_image(self):
        for path in CONFIG.rglob("*"):
            if path.is_file() and path.suffix != ".png":
                self.assertNotIn("WISTOS-INSTALL", path.read_text(), path)

    def test_only_tested_main_builds_are_published(self):
        workflow = (CONFIG.parent.parent / ".github/workflows/image.yml").read_text()
        job = workflow.split("\n  publish:\n")[1]
        self.assertIn("needs: [boot, android, install]", job)
        self.assertIn("if: github.ref == 'refs/heads/main'", job)

    def test_selftest_reports_every_required_check(self):
        import sys
        sys.path.insert(0, str(Path(__file__).parent / "boot"))
        import boot_test
        text = (CONFIG / "includes.chroot/usr/lib/wistos/selftest").read_text()
        self.assertEqual(boot_test.REQUIRED, set(re.findall(r"^check ([a-z-]+) ", text, re.M)))


if __name__ == "__main__":
    unittest.main()
