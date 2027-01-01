#!/usr/bin/env python3
"""The quick controls: what they ask of the system, and what they do when it says no."""
import importlib.machinery
import importlib.util
import json
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

sys.dont_write_bytecode = True
PATH = Path(__file__).resolve().parents[1] / "files/usr/lib/wisos/shell-quick"
loader = importlib.machinery.SourceFileLoader("quick", str(PATH))
quick = importlib.util.module_from_spec(importlib.util.spec_from_loader("quick", loader))
loader.exec_module(quick)


def screen(name, x=0, enabled=True, sizes=((1920, 1080), (1280, 720)), **more):
    modes = [{"id": str(i), "size": {"width": w, "height": h}, "refreshRate": 60} for i, (w, h) in enumerate(sizes)]
    return {"name": name, "connected": True, "enabled": enabled, "pos": {"x": x, "y": 0}, "scale": 1, "currentModeId": "0", "modes": modes, "rotation": 1, **more}


class Quick(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.home, self.said, self.asked = Path(tmp.name), {}, []
        (self.home / "radios/rfkill0").mkdir(parents=True)

        def run(*command, seconds=10):
            self.asked.append(" ".join(command))
            return self.said.get(" ".join(command), (True, ""))

        for name, value in (("run", run), ("CONFIG", self.home), ("AIRPLANE", self.home / "wisos-airplane"), ("BEFORE", self.home / "before"), ("RADIOS", self.home / "radios")):
            patch = mock.patch.object(quick, name, value)
            patch.start()
            self.addCleanup(patch.stop)

    def screens(self, *found):
        self.said["kscreen-doctor -j"] = True, json.dumps({"outputs": found})

    def test_airplane_brings_back_only_what_was_on(self):
        self.said |= {"nmcli radio wifi": (True, "enabled"), "nmcli radio wwan": (True, "disabled"), "bluetoothctl show": (True, "Powered: no")}
        self.assertEqual(quick.main(["airplane", "on"]), 0)
        self.assertIn("nmcli radio all off", self.asked)
        self.assertTrue(quick.airplane()["on"])
        self.asked.clear()
        self.assertEqual(quick.main(["airplane", "off"]), 0)
        self.assertEqual(self.asked, ["nmcli radio wifi on"])
        self.assertFalse(quick.airplane()["on"])

    def test_airplane_twice_does_not_forget_what_was_on(self):
        self.said["nmcli radio wifi"] = True, "enabled"
        quick.main(["airplane", "on"])
        self.said["nmcli radio wifi"] = True, "disabled"
        quick.main(["airplane", "on"])
        self.assertIn("wifi", (self.home / "wisos-airplane").read_text())

    def test_private_networks(self):
        self.said["nmcli -t -f UUID,TYPE,ACTIVE,NAME connection show"] = True, "u1:vpn:yes:Work\\: main\nu2:wireguard:no:Home\nu3:802-11-wireless:yes:Cafe"
        self.assertEqual(quick.vpns(), [{"id": "u1", "name": "Work: main", "on": True}, {"id": "u2", "name": "Home", "on": False}])

    def test_one_screen_is_never_switched_off(self):
        self.screens(screen("eDP-1"))
        for what in ("one", "other", "same", "right"):
            self.assertEqual(quick.main(["screens", what]), 1)
        self.assertEqual(set(self.asked), {"kscreen-doctor -j"})

    def test_side_by_side_counts_the_enlarged_width(self):
        self.screens(screen("HDMI-1"), screen("eDP-1", scale=1.25))
        quick.main(["screens", "right"])
        self.assertIn("output.eDP-1.position.0,0 output.HDMI-1.position.1536,0", self.asked[-1])

    def test_same_picture_uses_the_largest_common_size(self):
        self.screens(screen("eDP-1", sizes=((2560, 1600), (1920, 1080))), screen("HDMI-1", sizes=((1280, 720), (1920, 1080))))
        self.assertEqual(quick.main(["screens", "same"]), 0)
        self.assertIn("output.eDP-1.mode.1", self.asked[-1])
        self.assertIn("output.HDMI-1.mode.1", self.asked[-1])

    def test_same_picture_without_a_common_size_changes_nothing(self):
        self.screens(screen("eDP-1", sizes=((2560, 1600),)), screen("HDMI-1", sizes=((1280, 720),)))
        self.assertEqual(quick.main(["screens", "same"]), 1)
        self.assertEqual(self.asked, ["kscreen-doctor -j"])

    def test_back_restores_what_was_there(self):
        self.screens(screen("eDP-1", scale=1.5), screen("HDMI-1", enabled=False))
        quick.main(["screens", "other"])
        quick.main(["screens", "back"])
        self.assertEqual(self.asked[-1], "kscreen-doctor output.eDP-1.enable output.eDP-1.mode.0 output.eDP-1.scale.1.5 output.eDP-1.position.0,0 output.HDMI-1.disable")

    def test_arrangements_are_recognised(self):
        for what, second in (("right", screen("HDMI-1", 1920)), ("left", screen("HDMI-1", -1920)), ("same", screen("HDMI-1")), ("one", screen("HDMI-1", enabled=False))):
            self.assertEqual(quick.arrangement([screen("eDP-1"), second]), what)
        self.assertEqual(quick.arrangement([screen("eDP-1", enabled=False), screen("HDMI-1")]), "other")

    def test_a_silent_system_gives_an_empty_answer(self):
        quick.run = lambda *_, **__: (False, "")
        self.assertEqual(quick.state()["screens"], {"names": [], "now": "one"})
        self.assertEqual(quick.near(), [])

    def test_odd_words_are_refused(self):
        for words in ([], ["vpn", "x; rm", "on"], ["warmth", "9999"], ["press", "anything"], ["send", "../x"], ["screens", "off"]):
            self.assertEqual(quick.main(words), 2, words)
        self.assertEqual(self.asked, [])


if __name__ == "__main__":
    unittest.main(buffer=True)
