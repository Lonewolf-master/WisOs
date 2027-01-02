import json
import os
import re
import subprocess
import sys
import tempfile
import unittest
import xml.etree.ElementTree as xml
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import tree

ROOT = tree.ROOT
FILES = tree.files()


class ImageConfig(unittest.TestCase):
    def packages(self):
        return [line.strip() for f in sorted(ROOT.glob("platform/*/package-lists/*.list.chroot"))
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
        for path in (ROOT / "image/hooks/normal/0500-wisos.hook.chroot", FILES / "usr/lib/wisos/selftest",
                     FILES / "usr/bin/wisos-style", FILES / "usr/bin/wisos-android",
                     FILES / "usr/lib/wisos/android-setup", FILES / "usr/lib/wisos/android-download"):
            self.assertTrue(path.stat().st_mode & 0o100, path)

    def test_style_files_agree(self):
        import json
        share = FILES / "usr/share"
        style = share / "plasma/look-and-feel/org.wisos.desktop"
        for name, folder in (("org.wisos.desktop", style), *((i, style.parent / i) for i in ("org.wisos.centred", "org.wisos.dock", "org.wisos.wisos")), ("WisOs", share / "wallpapers/WisOs")):
            self.assertEqual(json.loads((folder / "metadata.json").read_text())["KPlugin"]["Id"], name)
        self.assertIn("LookAndFeelPackage=org.wisos.desktop", (share / "wisos/xdg/kdeglobals").read_text())
        for folder, spacers in ((style, 0), (style.parent / "org.wisos.centred", 2)):
            layout = (folder / "contents/layouts/org.kde.plasma.desktop-layout.js").read_text()
            self.assertIn("wisos-start", layout)
            self.assertEqual(layout.count("\naddSpacer();"), spacers)
        self.assertTrue((share / "icons/hicolor/scalable/apps/wisos-start.svg").is_file())
        self.assertTrue(list((share / "wallpapers/WisOs/contents/images").glob("*x*.jpg")))
        for one in (share / "wallpapers").glob("WisOs*"):
            self.assertEqual(json.loads((one / "metadata.json").read_text())["KPlugin"]["Id"], one.name)
            self.assertTrue(list((one / "contents/images").glob("2560x1440.*")), one)

    def test_island_is_in_every_style_and_stays_offline(self):
        import json
        share = FILES / "usr/share/plasma"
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
        for style in (FILES / "usr/share/plasma/look-and-feel").glob("org.wisos.*"):
            self.assertNotIn("ButtonsOn", (style / "contents/defaults").read_text(), style.name)
            order = (style / "contents/layouts/defaults").read_text()
            left = "XIA" if style.name == "org.wisos.dock" else "M"
            self.assertIn(f"[kwinrc][org.kde.kdecoration2]\nButtonsOnLeft={left}\nButtonsOnRight=", order)

    def test_build_keeps_its_own_version(self):
        # /etc/os-release also defines VERSION, so it must only be read in a subshell.
        build = (ROOT / "image/build.sh").read_text()
        self.assertNotRegex(build, r"(?m)^\s*(\.|source) /etc/os-release")

    def test_installer_limits_match_the_hardware_check(self):
        import json
        features = json.loads((ROOT / "components/hwcheck/features.json").read_text())["features"]
        system = next(f for f in features if f["id"] == "os")
        welcome = (FILES / "etc/calamares/modules/welcome.conf").read_text()
        self.assertEqual(float(re.search(r"requiredRam: (\S+)", welcome).group(1)), system["ram"])
        self.assertEqual(float(re.search(r"requiredStorage: (\S+)", welcome).group(1)), system["disk"])

    def test_boot_loaders_are_on_the_iso_for_offline_installs(self):
        lists = [f.read_text().split() for f in ROOT.glob("platform/amd64/package-lists/installer-*.list.binary")]
        # These two refuse to be installed together, so one list cannot hold both.
        self.assertFalse([names for names in lists if {"grub-efi", "grub-pc"} <= set(names)])
        names = sum(lists, [])
        self.assertLessEqual({"grub-efi", "grub-pc", "cryptsetup-initramfs", "keyutils"}, set(names))

    def test_every_style_is_offered_everywhere(self):
        share = FILES / "usr/share"
        styles = {"waterline", "horizon", "centred", "dock", "side"}
        modules = FILES / "etc/calamares/modules"
        self.assertEqual(set(re.findall(r"- id: (\w+)", (modules / "style.conf").read_text())), styles)
        self.assertEqual(set(re.findall(r"--default (\w+)", (modules / "setstyle.conf").read_text())), styles)
        self.assertEqual({p.stem for p in (share / "wisos/styles").glob("*.png")}, styles)
        self.assertEqual(len(list((share / "plasma/look-and-feel").glob("org.wisos.*"))), len(styles))

    def test_every_optional_feature_can_be_saved_by_the_installer(self):
        modules = FILES / "etc/calamares/modules"
        saved = set(re.findall(r"^    (\w+): ", (modules / "setfeatures.conf").read_text(), re.M))
        features = json.loads((ROOT / "components/hwcheck/features.json").read_text())["features"]
        self.assertEqual(saved, {"none"} | {f["id"] for f in features if f["state"] == "optional"})

    def test_installer_can_save_each_style(self):
        import os
        import subprocess
        import tempfile
        tool = FILES / "usr/bin/wisos-style"
        with tempfile.NamedTemporaryFile("r") as f:
            env = {**os.environ, "WISOS_DEFAULTS": f.name, "WISOS_DEFAULT_DESKTOP": f.name + ".desktop"}
            for style, package in (("waterline", "desktop"), ("horizon", "horizon"), ("centred", "centred"), ("dock", "dock"), ("side", "wisos")):
                subprocess.run([tool, "--default", style], env=env, check=True)
                self.assertIn(f"LookAndFeelPackage=org.wisos.{package}\n", Path(f.name).read_text())
                self.assertEqual(Path(f.name + ".desktop").read_text(), style + "\n")
            before = Path(f.name).read_text()
            self.assertNotEqual(subprocess.run([tool, "--default", "bad"], env=env, capture_output=True).returncode, 0)
            self.assertEqual(Path(f.name).read_text(), before)
            Path(f.name + ".desktop").unlink()

    def test_style_question_marks_the_one_in_use(self):
        import os
        import subprocess
        import tempfile
        with tempfile.TemporaryDirectory() as place:
            asked = Path(place, "asked")
            Path(place, "kdialog").write_text(f'#!/bin/sh\nprintf "%s\\n" "$@" >{asked}\nexit 1\n')
            Path(place, "kdialog").chmod(0o755)
            Path(place, "default").write_text("waterline\n")
            env = {**os.environ, "PATH": f"{place}:{os.environ['PATH']}", "XDG_CONFIG_HOME": place, "WISOS_DEFAULT_DESKTOP": f"{place}/default"}
            for chosen in ("waterline", "side"):  # nothing chosen yet, and after a choice
                if chosen == "side":
                    Path(place, "wisos-desktop").write_text("side\n")
                subprocess.run([FILES / "usr/bin/wisos-style"], env=env, check=True)
                words = asked.read_text().splitlines()
                self.assertEqual(words[words.index("--default") + 1], chosen)

    def test_android_is_locked_until_the_hardware_check_passes(self):
        hook = (ROOT / "image/hooks/normal/0500-wisos.hook.chroot").read_text()
        self.assertIn("systemctl mask waydroid-container.service", hook)
        setup = (FILES / "usr/lib/wisos/android-setup").read_text()
        self.assertLess(setup.index("\nwisos-hwcheck"), setup.index("systemctl unmask"))
        self.assertNotRegex(setup, r"ufw (disable|default|reset)")
        self.assertNotIn("android-images.json", (ROOT / "image/build.sh").read_text())  # never shipped in the ISO
        android = list((FILES / "usr/local/share/applications").glob("[Ww]aydroid*.desktop"))
        self.assertEqual(len(android), 2)
        for entry in android:
            self.assertRegex(entry.read_text(), r"(?m)^Exec=wisos-android", entry.name)

    def test_the_browser_is_wistoria(self):
        files = FILES
        # Debian's own file name in a place that comes first, so updates cannot bring the old name back.
        entry = (files / "usr/local/share/applications/chromium.desktop").read_text()
        self.assertIn("\nName=Wistoria\n", entry)
        self.assertIn("\nIcon=wistoria\n", entry)
        self.assertTrue((files / "usr/share/icons/hicolor/scalable/apps/wistoria.svg").exists())
        page = ROOT / "components/browser/wistoria"
        manifest = json.loads((page / "manifest.json").read_text())
        self.assertEqual(manifest["permissions"], ["search"])  # sees no page the user visits
        self.assertNotIn("host_permissions", manifest)
        self.assertTrue((page / manifest["chrome_url_overrides"]["newtab"]).exists())
        self.assertNotRegex((page / "newtab.html").read_text(), r"https?://")  # works offline, loads nothing

    def test_no_wallet_window_in_front_of_the_browser(self):
        settings = FILES / "etc/chromium.d/wistoria"
        with tempfile.TemporaryDirectory() as home:
            def flags():
                return subprocess.run(["sh", "-c", f'CHROMIUM_FLAGS=--x; . "{settings}"; echo "$CHROMIUM_FLAGS"'], text=True,
                                      env={"HOME": home, "PATH": os.environ["PATH"]}, capture_output=True, check=True).stdout.strip()
            loose = "--load-extension=/usr/share/wisos/wistoria --disable-features=NtpFooter,OptimizationHints"
            self.assertEqual(flags(), f"--x --password-store=basic {loose}")
            wallet = Path(home) / ".local/share/kwalletd/kdewallet.kwl"
            wallet.parent.mkdir(parents=True)
            wallet.touch()
            self.assertEqual(flags(), f"--x {loose}")
            (Path(home) / ".config/chromium/Default/Extensions").mkdir(parents=True)
            self.assertEqual(flags(), "--x --load-extension= --disable-features=NtpFooter,OptimizationHints")  # the packed one is there now

    def test_the_start_page_is_packed_and_signed(self):
        with tempfile.TemporaryDirectory() as root:
            name = subprocess.run([ROOT / "components/browser/pack-wistoria", root], check=True, capture_output=True, text=True).stdout.strip()
            self.assertRegex(name, "^[a-p]{32}$")
            note = json.loads((Path(root) / f"usr/share/chromium/extensions/{name}.json").read_text())
            self.assertEqual((Path(root) / note["external_crx"][1:]).read_bytes()[:8], b"Cr24\x03\0\0\0")
            self.assertEqual([one for one in Path(root).rglob("*") if one.suffix in (".pem", ".key")], [])

    def test_android_never_sees_hidden_folders(self):
        share = (FILES / "usr/lib/wisos/android-share").read_text()
        self.assertEqual(re.findall(r"lxc\.mount\.entry = (\S+)", share), ["$share"])
        self.assertIn("\nshare=/run/wisos-android ", share)
        self.assertIn("! -name '.*'", share)
        # As the user: as root it could be led to files the user may not see.
        self.assertRegex(share, r'runuser -u "\$user" -- bindfs')

    def test_android_command_refuses_a_file_that_is_not_an_app(self):
        import subprocess
        tool = FILES / "usr/bin/wisos-android"
        for args in (["install", str(tool)], ["install", "/missing.apk"], ["remove"], ["bad"]):
            shell = " ".join([str(tool), *args])
            result = subprocess.run(["script", "-qec", shell, "/dev/null"], capture_output=True, timeout=20)
            self.assertNotEqual(result.returncode, 0, args)

    def test_menu_entries_start_programs_that_exist(self):
        for folder in ("usr/share/applications", "usr/local/share/applications", "etc/xdg/autostart"):
            for entry in (FILES / folder).glob("wisos-*.desktop"):
                program = re.search(r"(?m)^Exec=(\S+)", entry.read_text()).group(1)
                # Debian's packages; the self-test looks for them.
                if program in ("systemsettings", "kcmshell6", "/usr/bin/quickshell"):
                    continue
                self.assertTrue((FILES / (program.lstrip("/") if program.startswith("/") else f"usr/bin/{program}")).stat().st_mode & 0o100, entry.name)

    def test_pages_of_a_pdf_can_be_drawn(self):
        """Without the second package a PDF opens and can be searched, but every page stays white."""
        packages = (ROOT / "platform/common/package-lists/desktop.list.chroot").read_text().split("\n")
        self.assertIn("qml6-module-qtquick-pdf", packages)
        self.assertIn("qt6-image-formats-plugin-pdf", packages)

    def test_the_menu_begins_with_our_programs(self):
        text = (ROOT / "components/desktop/files/etc/xdg/kicker-extra-favoritesrc").read_text()
        self.assertIn("IgnoreDefaults=true", text)
        first = re.search(r"^Prepend=(.+)$", text, re.M)[1].split(";")
        self.assertEqual(first[0], "wisos-files.desktop")
        self.assertFalse([one for one in first if "dolphin" in one or "systemsettings" in one])

    def test_every_password_question_has_a_plain_text(self):
        # Without a text of our own, KDE shows "run `/usr/lib/wisos/…' as the super user".
        root = Path(__file__).parents[1] / "components"
        asked = set()
        for file in root.glob("*/files/usr/**/*"):
            if file.is_file() and file.suffix not in (".policy", ".png", ".ttf", ".jpg"):
                text = file.read_text(errors="ignore")
                asked |= set(re.findall(r'pkexec["\s,]+(/usr/lib/wisos/[a-z-]+)', text))
                if "pkexec" in text:
                    asked |= set(re.findall(r'^HELPER = "(/usr/lib/wisos/[a-z-]+)"', text, re.M))
        self.assertIn("/usr/lib/wisos/disk-password", asked)
        self.assertGreaterEqual(len(asked), 5)
        told = {}
        for file in root.glob("*/files/usr/share/polkit-1/actions/*.policy"):
            for action in xml.parse(file).iter("action"):
                self.assertNotIn("/", action.find("message").text, file.name)
                notes = {one.get("key").rsplit(".", 1)[1]: one.text for one in action.iter("annotate")}
                told.setdefault(notes["path"], []).append((notes.get("argv1"), action.find("defaults/allow_active").text))
        self.assertEqual(asked - set(told), set())
        for path, actions in told.items():
            for what, active in actions:
                if active == "yes":
                    self.assertIn(what, ("look", "state"), path)

    def test_no_install_test_code_ships_in_the_image(self):
        for path in [*FILES.rglob("*"), *(ROOT / "image").rglob("*"), *(ROOT / "platform").rglob("*")]:
            if path.is_file() and path.suffix != ".png":
                self.assertNotIn(b"WISOS-INSTALL", path.read_bytes(), path)

    def test_only_tested_main_builds_are_published(self):
        workflow = (ROOT / ".github/workflows/image.yml").read_text()
        job = workflow.split("\n  publish:\n")[1]
        self.assertIn("needs: [boot, android, install, updates, portable]", job)
        self.assertIn("if: github.ref == 'refs/heads/main'", job)

    def test_selftest_reports_every_required_check(self):
        import sys
        sys.path.insert(0, str(Path(__file__).parent / "boot"))
        import boot_test
        text = (FILES / "usr/lib/wisos/selftest").read_text()
        self.assertEqual(boot_test.REQUIRED, set(re.findall(r"^check ([a-z-]+) ", text, re.M)))


if __name__ == "__main__":
    unittest.main()
