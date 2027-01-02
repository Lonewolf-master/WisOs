#!/usr/bin/env python3
"""The quick controls: what they ask of the system, and what they do when it says no."""
import json
import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

ENGINE = Path(__file__).resolve().parents[2] / "engine"
# Stands in for every program of the system: notes what it was asked, and says what the test prepared.
PRETEND = """#!/bin/bash
asked="${0##*/} $*"
echo "$asked" >>"$HOME/asked"
[[ -e $HOME/silent ]] && exit 1
[[ ${#asked} -lt 200 && -f "$HOME/said/$asked" ]] && cat "$HOME/said/$asked"
exit 0
"""


def screen(name, x=0, enabled=True, sizes=((1920, 1080), (1280, 720)), **more):
    modes = [{"id": str(i), "size": {"width": w, "height": h}, "refreshRate": 60} for i, (w, h) in enumerate(sizes)]
    return {"name": name, "connected": True, "enabled": enabled, "pos": {"x": x, "y": 0}, "scale": 1, "currentModeId": "0", "modes": modes, "rotation": 1, **more}


@unittest.skipUnless(shutil.which("cargo"), "needs Rust")
class Quick(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        folder = tempfile.TemporaryDirectory()
        cls.addClassCleanup(folder.cleanup)
        subprocess.run([ENGINE / "build.sh", folder.name], check=True)
        cls.tool = Path(folder.name) / "usr/lib/wisos/shell-quick"

    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.home = Path(tmp.name)
        for folder in ("radios/rfkill0", "bin", "said"):
            (self.home / folder).mkdir(parents=True)
        for name in ("nmcli", "bluetoothctl", "kscreen-doctor", "kwriteconfig6", "busctl", "kdeconnect-cli", "kdialog", "notify-send"):
            (self.home / "bin" / name).write_text(PRETEND)
            (self.home / "bin" / name).chmod(0o755)

    def say(self, asked, answer):
        (self.home / "said" / asked).write_text(answer + "\n")

    def run_tool(self, *words):
        """(how it ended, what it said, what it asked of others)"""
        asked = self.home / "asked"
        asked.write_text("")
        done = subprocess.run([self.tool, *words], capture_output=True, text=True, check=False, env={
            "PATH": f"{self.home / 'bin'}:{os.environ['PATH']}", "HOME": str(self.home), "XDG_CONFIG_HOME": str(self.home), "XDG_CONFIG_DIRS": str(self.home / "xdg"),
            "XDG_RUNTIME_DIR": str(self.home), "WISOS_RADIOS": str(self.home / "radios")})
        return done.returncode, done.stdout, asked.read_text().splitlines()

    def state(self):
        return json.loads(self.run_tool("state")[1])

    def screens(self, *found):
        self.say("kscreen-doctor -j", json.dumps({"outputs": found}))

    def test_airplane_brings_back_only_what_was_on(self):
        self.say("nmcli radio wifi", "enabled")
        self.say("nmcli radio wwan", "disabled")
        self.say("bluetoothctl show", "Powered: no")
        code, _, asked = self.run_tool("airplane", "on")
        self.assertEqual(code, 0)
        self.assertIn("nmcli radio all off", asked)
        self.assertEqual(self.state()["airplane"], {"there": True, "on": True})
        self.assertEqual(self.run_tool("airplane", "off")[::2], (0, ["nmcli radio wifi on"]))
        self.assertFalse(self.state()["airplane"]["on"])

    def test_airplane_twice_does_not_forget_what_was_on(self):
        self.say("nmcli radio wifi", "enabled")
        self.say("bluetoothctl show", "Name: x\n\tPowered: yes")
        self.assertIn("bluetoothctl power off", self.run_tool("airplane", "on")[2])
        self.say("nmcli radio wifi", "disabled")
        self.run_tool("airplane", "on")
        self.assertEqual(self.run_tool("airplane", "off")[2], ["nmcli radio wifi on", "bluetoothctl power on"])

    def test_private_networks(self):
        self.say("nmcli -t -f UUID,TYPE,ACTIVE,NAME connection show", "u1:vpn:yes:Work\\: main\nu2:wireguard:no:Home\nu3:802-11-wireless:yes:Cafe")
        self.assertEqual(self.state()["vpns"], [{"id": "u1", "name": "Work: main", "on": True}, {"id": "u2", "name": "Home", "on": False}])

    def test_one_screen_is_never_switched_off(self):
        self.screens(screen("eDP-1"))
        for what in ("one", "other", "same", "right"):
            self.assertEqual(self.run_tool("screens", what)[::2], (1, ["kscreen-doctor -j"]))

    def test_side_by_side_counts_the_enlarged_width(self):
        self.screens(screen("HDMI-1"), screen("eDP-1", scale=1.25))
        self.assertIn("output.eDP-1.position.0,0 output.HDMI-1.position.1536,0", self.run_tool("screens", "right")[2][-1])
        self.screens(screen("HDMI-1", rotation=2), screen("eDP-1"))
        self.assertIn("output.eDP-1.position.1080,0 output.HDMI-1.position.0,0", self.run_tool("screens", "left")[2][-1])

    def test_same_picture_uses_the_largest_common_size(self):
        self.screens(screen("eDP-1", sizes=((2560, 1600), (1920, 1080))), screen("HDMI-1", sizes=((1280, 720), (1920, 1080))))
        code, _, asked = self.run_tool("screens", "same")
        self.assertEqual(code, 0)
        self.assertIn("output.eDP-1.mode.1", asked[-1])
        self.assertIn("output.HDMI-1.mode.1", asked[-1])

    def test_same_picture_without_a_common_size_changes_nothing(self):
        self.screens(screen("eDP-1", sizes=((2560, 1600),)), screen("HDMI-1", sizes=((1280, 720),)))
        self.assertEqual(self.run_tool("screens", "same")[::2], (1, ["kscreen-doctor -j"]))

    def test_back_restores_what_was_there(self):
        self.screens(screen("HDMI-1", enabled=False), screen("eDP-1", scale=1.5))
        self.run_tool("screens", "other")
        self.assertEqual(self.run_tool("screens", "back")[2], ["kscreen-doctor output.eDP-1.enable output.eDP-1.mode.0 output.eDP-1.scale.1.5 output.eDP-1.rotation.normal output.eDP-1.position.0,0 output.HDMI-1.disable"])

    def test_one_screen_grows_and_the_other_makes_room(self):
        self.screens(screen("HDMI-1", 1920), screen("eDP-1"))
        code, _, asked = self.run_tool("screen", "eDP-1", "scale", "150")
        self.assertEqual(code, 0)
        self.assertIn("output.eDP-1.scale.1.5 output.eDP-1.rotation.normal output.eDP-1.position.0,0", asked[-1])
        self.assertIn("output.HDMI-1.position.1280,0", asked[-1])
        self.assertIn("output.HDMI-1.position.1080,0", self.run_tool("screen", "eDP-1", "turn", "left")[2][-1])

    def test_a_turned_screen_goes_back_turned(self):
        self.screens(screen("eDP-1", rotation=8))
        self.assertEqual(self.run_tool("screen", "eDP-1", "turn", "normal")[0], 0)
        self.assertIn("output.eDP-1.rotation.right", self.run_tool("screens", "back")[2][0])

    def test_the_scale_still_fits_a_smaller_size(self):
        self.screens(screen("eDP-1", scale=2, sizes=((1920, 1080), (1280, 720))))
        self.assertIn("output.eDP-1.mode.1 output.eDP-1.scale.1.5", self.run_tool("screen", "eDP-1", "mode", "1")[2][-1])

    def test_what_a_screen_cannot_do_is_not_asked(self):
        self.screens(screen("eDP-1", sizes=((1280, 800),)), screen("HDMI-1", enabled=False))
        for words in (("eDP-1", "scale", "175"), ("eDP-1", "scale", "110"), ("eDP-1", "scale", "x"), ("eDP-1", "mode", "9"), ("eDP-1", "turn", "round"), ("HDMI-1", "scale", "100"), ("DP-9", "turn", "left")):
            self.assertEqual(self.run_tool("screen", *words)[::2], (1, ["kscreen-doctor -j"]), words)
        found = self.state()["outputs"]
        self.assertEqual([(one["name"], one["scale"], one["scales"], one["turn"]) for one in found], [("eDP-1", 100, [100, 125, 150], "normal")])

    def test_arrangements_are_recognised(self):
        for what, second in (("right", screen("HDMI-1", 1920)), ("left", screen("HDMI-1", -1920)), ("same", screen("HDMI-1")), ("one", screen("HDMI-1", enabled=False))):
            self.screens(second, screen("eDP-1"))
            self.assertEqual(self.state()["screens"], {"names": ["eDP-1", "HDMI-1"], "now": what})
        self.screens(screen("eDP-1", enabled=False, vendor="Big", model="One"), screen("HDMI-1"))
        self.assertEqual(self.state()["screens"], {"names": ["Big One", "HDMI-1"], "now": "other"})

    def test_what_the_user_set(self):
        now = self.state()
        self.assertEqual((now["warmth"], now["sticky"], now["reader"]), (4500, False, False))
        (self.home / "kwinrc").write_text("[NightColor]\nNightTemperature=3000\n")
        (self.home / "kaccessrc").write_text("[Keyboard]\nStickyKeys=true\n[ScreenReader]\nEnabled=true\n")
        now = self.state()
        self.assertEqual((now["warmth"], now["sticky"], now["reader"]), (3000, True, True))
        self.assertEqual(self.run_tool("warmth", "3500")[2], ["kwriteconfig6 --notify --type int --file kwinrc --group NightColor --key NightTemperature 3500"])

    def test_sending_files(self):
        self.say("kdeconnect-cli --list-available --id-name-only", "abcdefgh_1 My phone\nbad")
        self.assertEqual(json.loads(self.run_tool("near")[1]), [{"id": "abcdefgh_1", "name": "My phone"}])
        code, _, asked = self.run_tool("send", "abcdefgh_1", "/a b", "/c")
        self.assertEqual(code, 0)
        self.assertEqual(asked[1:], ["kdeconnect-cli --device abcdefgh_1 --share /a b", "kdeconnect-cli --device abcdefgh_1 --share /c",
                                     "notify-send --app-name=WisOs --icon=document-send Sending files On the way to My phone: 2"])
        # Closing the window for choosing sends nothing and is no mistake.
        self.assertEqual([one.split()[0] for one in self.run_tool("send", "abcdefgh_1")[2]], ["kdialog"])

    def test_a_silent_system_gives_an_empty_answer(self):
        (self.home / "silent").touch()
        now = self.state()
        self.assertEqual((now["screens"], now["vpns"]), ({"names": [], "now": "one"}, []))
        self.assertEqual(self.run_tool("near")[1], "[]\n")
        self.assertEqual(self.run_tool("press", "reader")[0], 1)

    def test_odd_words_are_refused(self):
        for words in ([], ["vpn", "x; rm", "on"], ["warmth", "9999"], ["warmth", "+300"], ["press", "anything"], ["send", "../x"], ["send", "--device-x"], ["send", "abcdefgh", "--x"], ["screens", "off"]):
            self.assertEqual(self.run_tool(*words)[::2], (2, []), words)


if __name__ == "__main__":
    unittest.main(buffer=True)
