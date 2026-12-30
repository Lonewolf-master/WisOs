import json
import os
import re
import subprocess
import tempfile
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
        for path in ("hooks/normal/0500-wisos.hook.chroot", "includes.chroot/usr/lib/wisos/selftest",
                     "includes.chroot/usr/bin/wisos-style", "includes.chroot/usr/bin/wisos-android",
                     "includes.chroot/usr/lib/wisos/android-setup", "includes.chroot/usr/lib/wisos/android-download"):
            self.assertTrue((CONFIG / path).stat().st_mode & 0o100, path)

    def test_style_files_agree(self):
        import json
        share = CONFIG / "includes.chroot/usr/share"
        style = share / "plasma/look-and-feel/org.wisos.desktop"
        for name, folder in (("org.wisos.desktop", style), *((i, style.parent / i) for i in ("org.wisos.centred", "org.wisos.dock", "org.wisos.wisos")), ("WisOs", share / "wallpapers/WisOs")):
            self.assertEqual(json.loads((folder / "metadata.json").read_text())["KPlugin"]["Id"], name)
        self.assertIn("LookAndFeelPackage=org.wisos.desktop", (share / "wisos/xdg/kdeglobals").read_text())
        for folder, spacers in ((style, 0), (style.parent / "org.wisos.centred", 2)):
            layout = (folder / "contents/layouts/org.kde.plasma.desktop-layout.js").read_text()
            self.assertIn("wisos-start", layout)
            self.assertEqual(layout.count("\naddSpacer();"), spacers)
        self.assertTrue((share / "icons/hicolor/scalable/apps/wisos-start.svg").is_file())
        self.assertTrue(list((share / "wallpapers/WisOs/contents/images").glob("*x*.png")))

    def test_island_is_in_every_style_and_stays_offline(self):
        import json
        share = CONFIG / "includes.chroot/usr/share/plasma"
        island = share / "plasmoids/org.wisos.island"
        self.assertEqual(json.loads((island / "metadata.json").read_text())["KPlugin"]["Id"], island.name)
        for layout in (share / "look-and-feel").glob("org.wisos.*/contents/layouts/*.js"):
            self.assertEqual(layout.read_text().count('addWidget("org.wisos.island")'), 1, layout)
        dock = (share / "look-and-feel/org.wisos.dock/contents/layouts/org.kde.plasma.desktop-layout.js").read_text()
        self.assertIn('island.writeConfig("floating", false)', dock)  # its menu bar is already at the top
        for source in island.rglob("*.qml"):
            self.assertNotRegex(source.read_text(), r"XMLHttpRequest|https?://|executable|Qt\.openUrl", source)

    def test_window_button_order_is_where_kde_reads_it(self):
        # KDE ignores the button order in "defaults"; it only reads "layouts/defaults".
        for style in (CONFIG / "includes.chroot/usr/share/plasma/look-and-feel").glob("org.wisos.*"):
            self.assertNotIn("ButtonsOn", (style / "contents/defaults").read_text(), style.name)
            order = (style / "contents/layouts/defaults").read_text()
            left = "XIA" if style.name == "org.wisos.dock" else "M"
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
        self.assertEqual({p.stem for p in (share / "wisos/styles").glob("*.png")}, styles)
        self.assertEqual(len(list((share / "plasma/look-and-feel").glob("org.wisos.*"))), len(styles))

    def test_every_optional_feature_can_be_saved_by_the_installer(self):
        modules = CONFIG / "includes.chroot/etc/calamares/modules"
        saved = set(re.findall(r"^    (\w+): ", (modules / "setfeatures.conf").read_text(), re.M))
        features = json.loads((CONFIG.parent.parent / "components/hwcheck/features.json").read_text())["features"]
        self.assertEqual(saved, {"none"} | {f["id"] for f in features if f["state"] == "optional"})

    def test_installer_can_save_each_style(self):
        import os
        import subprocess
        import tempfile
        tool = CONFIG / "includes.chroot/usr/bin/wisos-style"
        with tempfile.NamedTemporaryFile("r") as f:
            env = {**os.environ, "WISOS_DEFAULTS": f.name}
            for style, package in (("classic", "desktop"), ("centred", "centred"), ("dock", "dock"), ("side", "wisos")):
                subprocess.run([tool, "--default", style], env=env, check=True)
                self.assertIn(f"LookAndFeelPackage=org.wisos.{package}\n", Path(f.name).read_text())
            before = Path(f.name).read_text()
            self.assertNotEqual(subprocess.run([tool, "--default", "bad"], env=env, capture_output=True).returncode, 0)
            self.assertEqual(Path(f.name).read_text(), before)

    def test_android_is_locked_until_the_hardware_check_passes(self):
        hook = (CONFIG / "hooks/normal/0500-wisos.hook.chroot").read_text()
        self.assertIn("systemctl mask waydroid-container.service", hook)
        setup = (CONFIG / "includes.chroot/usr/lib/wisos/android-setup").read_text()
        self.assertLess(setup.index("\nwisos-hwcheck"), setup.index("systemctl unmask"))
        self.assertNotRegex(setup, r"ufw (disable|default|reset)")
        self.assertNotIn("android-images.json", (CONFIG.parent / "build.sh").read_text())  # never shipped in the ISO
        android = list((CONFIG / "includes.chroot/usr/local/share/applications").glob("[Ww]aydroid*.desktop"))
        self.assertEqual(len(android), 2)
        for entry in android:
            self.assertRegex(entry.read_text(), r"(?m)^Exec=wisos-android", entry.name)

    def test_the_browser_is_wistoria(self):
        files = CONFIG / "includes.chroot"
        # Debian's own file name in a place that comes first, so updates cannot bring the old name back.
        entry = (files / "usr/local/share/applications/chromium.desktop").read_text()
        self.assertIn("\nName=Wistoria\n", entry)
        self.assertIn("\nIcon=wistoria\n", entry)
        self.assertTrue((files / "usr/share/icons/hicolor/scalable/apps/wistoria.svg").exists())
        page = CONFIG.parent / "wistoria"
        manifest = json.loads((page / "manifest.json").read_text())
        self.assertEqual(manifest["permissions"], ["search"])  # sees no page the user visits
        self.assertNotIn("host_permissions", manifest)
        self.assertTrue((page / manifest["chrome_url_overrides"]["newtab"]).exists())
        self.assertNotRegex((page / "newtab.html").read_text(), r"https?://")  # works offline, loads nothing

    def test_no_wallet_window_in_front_of_the_browser(self):
        settings = CONFIG / "includes.chroot/etc/chromium.d/wistoria"
        with tempfile.TemporaryDirectory() as home:
            def flags():
                return subprocess.run(["sh", "-c", f'CHROMIUM_FLAGS=--x; . "{settings}"; echo "$CHROMIUM_FLAGS"'], text=True,
                                      env={"HOME": home, "PATH": os.environ["PATH"]}, capture_output=True, check=True).stdout.strip()
            loose = "--load-extension=/usr/share/wisos/wistoria"
            self.assertEqual(flags(), f"--x --password-store=basic {loose}")
            wallet = Path(home) / ".local/share/kwalletd/kdewallet.kwl"
            wallet.parent.mkdir(parents=True)
            wallet.touch()
            self.assertEqual(flags(), f"--x {loose}")
            (Path(home) / ".config/chromium/Default/Extensions").mkdir(parents=True)
            self.assertEqual(flags(), "--x --load-extension=")  # the packed one is there now

    def test_the_start_page_is_packed_and_signed(self):
        with tempfile.TemporaryDirectory() as root:
            name = subprocess.run([CONFIG.parent / "pack-wistoria", root], check=True, capture_output=True, text=True).stdout.strip()
            self.assertRegex(name, "^[a-p]{32}$")
            note = json.loads((Path(root) / f"usr/share/chromium/extensions/{name}.json").read_text())
            self.assertEqual((Path(root) / note["external_crx"][1:]).read_bytes()[:8], b"Cr24\x03\0\0\0")
            self.assertEqual([one for one in Path(root).rglob("*") if one.suffix in (".pem", ".key")], [])

    def test_android_never_sees_hidden_folders(self):
        share = (CONFIG / "includes.chroot/usr/lib/wisos/android-share").read_text()
        self.assertEqual(re.findall(r"lxc\.mount\.entry = (\S+)", share), ["$share"])
        self.assertIn("\nshare=/run/wisos-android ", share)
        self.assertIn("! -name '.*'", share)
        # As the user: as root it could be led to files the user may not see.
        self.assertRegex(share, r'runuser -u "\$user" -- bindfs')

    def test_android_command_refuses_a_file_that_is_not_an_app(self):
        import subprocess
        tool = CONFIG / "includes.chroot/usr/bin/wisos-android"
        for args in (["install", str(tool)], ["install", "/missing.apk"], ["remove"], ["bad"]):
            shell = " ".join([str(tool), *args])
            result = subprocess.run(["script", "-qec", shell, "/dev/null"], capture_output=True, timeout=20)
            self.assertNotEqual(result.returncode, 0, args)

    def test_menu_entries_start_programs_that_exist(self):
        for folder in ("usr/share/applications", "usr/local/share/applications", "etc/xdg/autostart"):
            for entry in (CONFIG / "includes.chroot" / folder).glob("wisos-*.desktop"):
                program = re.search(r"(?m)^Exec=(\S+)", entry.read_text()).group(1)
                self.assertTrue((CONFIG / "includes.chroot" / (program.lstrip("/") if program.startswith("/") else f"usr/bin/{program}")).stat().st_mode & 0o100, entry.name)

    def test_no_install_test_code_ships_in_the_image(self):
        for path in CONFIG.rglob("*"):
            if path.is_file() and path.suffix != ".png":
                self.assertNotIn("WISOS-INSTALL", path.read_text(), path)

    def test_only_tested_main_builds_are_published(self):
        workflow = (CONFIG.parent.parent / ".github/workflows/image.yml").read_text()
        job = workflow.split("\n  publish:\n")[1]
        self.assertIn("needs: [boot, android, install, updates, portable]", job)
        self.assertIn("if: github.ref == 'refs/heads/main'", job)

    def test_selftest_reports_every_required_check(self):
        import sys
        sys.path.insert(0, str(Path(__file__).parent / "boot"))
        import boot_test
        text = (CONFIG / "includes.chroot/usr/lib/wisos/selftest").read_text()
        self.assertEqual(boot_test.REQUIRED, set(re.findall(r"^check ([a-z-]+) ", text, re.M)))


if __name__ == "__main__":
    unittest.main()
