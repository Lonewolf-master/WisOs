#!/usr/bin/env python3
"""The simple choices of Settings, with pretend KDE tools."""
import json
import os
import re
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

FILES = Path(__file__).resolve().parent.parent / "files/usr"
TABLE = FILES / "share/wisos/shell/choices.json"
BUS = r"""#!/bin/bash
echo "busctl $*" >>"$CALLS"
case "$*" in
*devicesSysNames*) echo '{"type":"v","data":[{"type":"as","data":["event3","event5"]}]}' ;;
*event3*"pointer touchpad") printf 'b true\nb false\n' ;;
*event5*"pointer touchpad") printf 'b true\nb true\n' ;;
*get-property*pointerAcceleration) echo "d 0.5" ;;
*get-property*) echo "b true" ;;
esac
"""
TOOLS = {"busctl": BUS, **{name: f'#!/bin/bash\necho "{name} $*" >>"$CALLS"\n' for name in ("kwriteconfig6", "plasma-apply-colorscheme", "plasma-apply-cursortheme", "plasma-changeicons")}}


@unittest.skipUnless(shutil.which("cargo"), "needs Rust")
class Choices(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        folder = tempfile.TemporaryDirectory()
        cls.addClassCleanup(folder.cleanup)
        subprocess.run([FILES.parents[2] / "engine/build.sh", folder.name], check=True)
        cls.tool = Path(folder.name) / "usr/lib/wisos/shell-choices"

    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.home = Path(folder.name)
        for name, text in TOOLS.items():
            (self.home / name).write_text(text)
            (self.home / name).chmod(0o755)
        (self.home / "power/BAT0").mkdir(parents=True)

    def run_tool(self, *words):
        calls = self.home / "calls"
        calls.write_text("")
        done = subprocess.run([self.tool, *words], capture_output=True, text=True, check=False, env={
            "PATH": f"{self.home}:{os.environ['PATH']}", "HOME": str(self.home), "XDG_CONFIG_HOME": str(self.home), "XDG_CONFIG_DIRS": str(self.home / "xdg"),
            "CALLS": str(calls), "WISOS_CHANGEICONS": str(self.home / "plasma-changeicons"), "WISOS_CHOICES": str(TABLE), "WISOS_POWER": str(self.home / "power")})
        return done, calls.read_text()

    def now(self):
        return {one["id"]: one["now"] for one in json.loads(self.run_tool("get")[0].stdout)}

    def test_the_table(self):
        pages = {one["id"] for one in json.loads((TABLE.parent / "settings.json").read_text())}
        table = json.loads(TABLE.read_text())
        self.assertEqual(len({one["id"] for one in table}), len(table))
        for one in table:
            self.assertIn(one["page"], pages)
            self.assertNotRegex(one["name"] + one.get("hint", ""), r"(?i)kde|plasma|kwin|linux|debian")
            if "special" not in one:
                self.assertIn(one["default"], [option[0] for option in one["options"]])
                for option in one["options"]:
                    self.assertEqual(len(option[2]), len(one["keys"]), one["id"])

    def test_a_new_user_sees_the_usual(self):
        now = self.now()
        self.assertEqual((now["motion"], now["edge-half"], now["lock-after"], now["lid"], now["letters"], now["dark"]), ("usual", "on", "5", "sleep", "10", "light"))
        self.assertNotIn("", [value for name, value in now.items() if name != "x"])

    def test_what_the_user_and_the_system_changed(self):
        (self.home / "xdg").mkdir()
        (self.home / "xdg/kscreenlockerrc").write_text("[Daemon]\nAutolock=true\nTimeout=15\n")
        (self.home / "powerdevilrc").write_text("[AC][SuspendAndShutdown]\nAutoSuspendAction=0\nAutoSuspendIdleTimeoutSec=900\n[AC][Display]\nTurnOffDisplayIdleTimeoutSec=77\n")
        (self.home / "kdeglobals").write_text("[KDE]\nAnimationDurationFactor=0.50\n[General]\nfont=Inter,14,-1\n[Colors:Window]\nBackgroundNormal=32,35,38\n")
        now = self.now()
        self.assertEqual((now["lock-after"], now["sleep-plug"], now["motion"], now["letters"], now["dark"]), ("15", "never", "quick", "14", "dark"))
        self.assertEqual(now["screen-plug"], "")

    def test_setting_writes_and_tells(self):
        done, calls = self.run_tool("set", "sleep-battery", "m30")
        self.assertEqual(done.returncode, 0, done.stderr)
        self.assertIn("--file powerdevilrc --group Battery --group SuspendAndShutdown --key AutoSuspendIdleTimeoutSec 1800", calls)
        self.assertIn("reparseConfiguration", calls)
        self.assertIn("plasma-apply-colorscheme WisOsWaterlineDark", self.run_tool("set", "dark", "dark")[1])
        self.assertIn("--size 48", self.run_tool("set", "pointer", "48")[1])
        self.assertIn("--key font Noto Sans,14,", self.run_tool("set", "letters", "14")[1])

    def test_sticks_and_pointer(self):
        calls = self.run_tool("set", "sticks", "on")[1]
        self.assertIn("--key AutomountEnabled true", calls)
        self.assertNotIn("AutomountOnLogin", calls)  # only what is plugged in, never the disks of the PC
        self.assertIn("loadModule s device_automounter", calls.split("setModuleAutoloading sb device_automounter true")[1])
        self.assertNotIn(" loadModule", self.run_tool("set", "sticks", "off")[1])
        (self.home / "kcminputrc").write_text("[Mouse]\ncursorSize=48\n")
        self.assertIn("Breeze_Light --size 48", self.run_tool("set", "pointer-colour", "light")[1])

    def test_light_and_dark_follow_the_day_only_when_wanted(self):
        self.assertNotIn("colorscheme", self.run_tool("follow", "dark")[1])
        self.assertNotIn("colorscheme", self.run_tool("set", "dark", "auto")[1])
        (self.home / "kdeglobals").write_text("[WisOs]\nLook=auto\n")
        self.assertEqual(self.now()["dark"], "auto")
        calls = self.run_tool("follow", "dark")[1]
        self.assertIn("plasma-apply-colorscheme WisOsWaterlineDark", calls)
        self.assertIn("--key theme __aurorae__svg__WisOsWaterlineDark", calls)
        for design, wanted in (("horizon", "WisOsHorizonDark"), ("dock", "BreezeDark")):
            (self.home / "wisos-desktop").write_text(design + "\n")
            self.assertIn(f"plasma-apply-colorscheme {wanted}\n", self.run_tool("follow", "dark")[1])
        self.assertNotIn("colorscheme", self.run_tool("follow", "light")[1])  # it is light already
        self.assertEqual(self.run_tool("follow", "red")[0].returncode, 2)

    def test_folders_keep_the_colours_of_the_design(self):
        for now, option, wanted in (("WisOs-Horizon", "thick", "WisOs-Horizon-Thick"), ("WisOs-Horizon-Thick", "thick", "WisOs-Horizon-Thick"), ("WisOs-Waterline-Thick", "slim", "WisOs-Waterline"), ("breeze", "thick", "WisOs-Waterline-Thick"), ("WisOs-Horizon-Thick", "yellow", "WisOs-Horizon-Yellow"), ("WisOs-Horizon-Yellow", "slim", "WisOs-Horizon")):
            (self.home / "kdeglobals").write_text(f"[Icons]\nTheme={now}\n")
            self.assertIn(f"plasma-changeicons {wanted}\n", self.run_tool("set", "folders", option)[1])

    def test_every_accent_can_be_read(self):
        theme = (TABLE.parent / "Theme.qml").read_text()
        light = lambda colour: sum(part * (one / 12.92 if one <= 0.03928 else ((one + 0.055) / 1.055) ** 2.4) for part, one in zip((0.2126, 0.7152, 0.0722), (int(colour[i:i + 2], 16) / 255 for i in (1, 3, 5))))
        contrast = lambda one, other: (max(light(one), light(other)) + 0.05) / (min(light(one), light(other)) + 0.05)
        found = dict((name, (day, night)) for name, day, night in re.findall(r'(\w+): \["(#\w{6})", "(#\w{6})"\]', theme))
        options = next(one for one in json.loads(TABLE.read_text()) if one["id"] == "accent")["options"]
        self.assertEqual({one[0] for one in options} - {"design"}, set(found))
        for name, (day, night) in found.items():
            for surface, colour in (("#eaf2ec", day), ("#f6f8fc", day), ("#0d3138", night), ("#161d2e", night)):
                self.assertGreaterEqual(contrast(surface, colour), 4.5, (name, surface))
        self.assertIn("--accent-color #8f6fe0", self.run_tool("set", "accent", "violet")[1])
        self.assertIn("--key AccentColor --delete", self.run_tool("set", "accent", "design")[1])

    def test_mouse_and_touchpad_are_told_apart(self):
        self.assertEqual(self.now()["touchpad-pointerAcceleration"], "0.5")
        calls = self.run_tool("set", "touchpad-tapToClick", "false")[1]
        self.assertIn("InputDevice/event5 org.kde.KWin.InputDevice tapToClick b false", calls)
        self.assertNotIn("set-property org.kde.KWin /org/kde/KWin/InputDevice/event3", calls)

    def test_nothing_else_can_be_set(self):
        for words in (("set", "dark", "x"), ("set", "nope", "on"), ("set", "motion", "0; rm")):
            done, calls = self.run_tool(*words)
            self.assertEqual((done.returncode, calls), (2, ""))


if __name__ == "__main__":
    unittest.main()
