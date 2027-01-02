#!/usr/bin/env python3
"""The first-start choices must never leave a screen the user cannot read."""
import importlib.machinery
import importlib.util
import json
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from types import SimpleNamespace
from unittest import mock

sys.dont_write_bytecode = True
PATH = Path(__file__).resolve().parent.parent / "files/usr/bin/wisos-welcome"
loader = importlib.machinery.SourceFileLoader("welcome", str(PATH))
welcome = importlib.util.module_from_spec(importlib.util.spec_from_loader("welcome", loader))
loader.exec_module(welcome)

OUTPUTS = json.dumps({"outputs": [{"name": "eDP-1", "enabled": True, "connected": True, "scale": 1.0},
                                  {"name": "HDMI-1", "enabled": False, "connected": True, "scale": 1.0}]})


class Welcome(unittest.TestCase):
    def answer(self, choose, first, second=0, missed=0):
        """Runs one page with these answers and returns the commands it ran.
        The screen misses its new size as often as "missed" says."""
        commands, screen = [], {"scale": 1.0, "missed": missed}

        def run(command, **_):
            commands.append(command)
            text, code = "", 0
            if command[:2] == ["kscreen-doctor", "-j"]:
                text = OUTPUTS.replace('"scale": 1.0', f'"scale": {screen["scale"]}')
            elif command[0] == "kscreen-doctor":
                if screen["missed"]:
                    screen["missed"] -= 1
                else:
                    screen["scale"] = float(command[1].split("scale.")[1])
            elif "--yesno" in command:
                if second is None:
                    raise subprocess.TimeoutExpired(command, 1)
                code = second
            elif command[0] == "kdialog":
                text, code = first or "", 0 if first is not None else 1
            return SimpleNamespace(stdout=text, returncode=code)

        with mock.patch.object(welcome.subprocess, "run", lambda command, **o: run(list(command), **o)), mock.patch.object(welcome.time, "sleep"):
            choose()
        self.shown = [" ".join(c) for c in commands if c[0] == "kdialog"]
        return [" ".join(c) for c in commands if c[0] in ("kscreen-doctor", "kwriteconfig6") and "-j" not in c]

    def test_size_is_kept_when_confirmed(self):
        self.assertEqual(self.answer(lambda: welcome.choose_size(welcome.screens()), "1.5"), ["kscreen-doctor output.eDP-1.scale.1.5"])

    def test_size_goes_back_when_refused_or_not_answered(self):
        for second in (1, None):
            self.assertEqual(self.answer(lambda: welcome.choose_size(welcome.screens()), "2", second)[-1], "kscreen-doctor output.eDP-1.scale.1.0")

    def test_a_missed_size_is_asked_for_again(self):
        self.assertEqual(self.answer(lambda: welcome.choose_size(welcome.screens()), "1.25", missed=1), ["kscreen-doctor output.eDP-1.scale.1.25"] * 2)
        self.assertIn("Keep this size", self.shown[-1])

    def test_says_so_when_the_screen_never_takes_it(self):
        self.answer(lambda: welcome.choose_size(welcome.screens()), "1.25", missed=9)
        self.assertIn("did not take the new size", self.shown[-1])

    def test_closing_a_window_changes_nothing(self):
        self.assertEqual(self.answer(lambda: welcome.choose_size(welcome.screens()), None), [])
        self.assertEqual(self.answer(welcome.choose_privacy, None), [])

    def test_waits_until_the_desktop_knows_the_screens(self):
        answers = [subprocess.TimeoutExpired("kscreen-doctor", 10), SimpleNamespace(stdout=""), SimpleNamespace(stdout=OUTPUTS)]
        with mock.patch.object(welcome, "run", side_effect=answers), mock.patch.object(welcome.time, "sleep"):
            self.assertEqual(welcome.screens(), {"eDP-1": 1.0})

    def test_questions_still_come_when_the_screens_stay_unknown(self):
        with tempfile.TemporaryDirectory() as home, mock.patch.dict(os.environ, {"XDG_CONFIG_HOME": home}), \
                mock.patch.object(sys, "argv", ["wisos-welcome", "--first"]), mock.patch.object(welcome, "choose_privacy") as privacy, \
                mock.patch.object(welcome, "screens", return_value={}), mock.patch.object(welcome.subprocess, "run"):
            welcome.main()
            self.assertTrue(privacy.called)
            self.assertTrue((Path(home) / "wisos/welcome-done").exists())

    def test_says_so_when_the_screen_stays_silent(self):
        with mock.patch.object(sys, "argv", ["wisos-welcome"]), mock.patch.object(welcome, "screens", return_value={}), \
                mock.patch.object(welcome, "kwin", return_value="[]"), mock.patch.object(welcome.signal, "signal"), \
                mock.patch.object(welcome, "choose_privacy") as privacy, mock.patch.object(welcome, "ask") as ask:
            welcome.main()
        self.assertIn("gives no answer just now", ask.call_args[0][1])
        self.assertTrue(privacy.called)

    def test_a_fault_before_the_questions_does_not_skip_them_for_ever(self):
        with tempfile.TemporaryDirectory() as home, mock.patch.dict(os.environ, {"XDG_CONFIG_HOME": home}), \
                mock.patch.object(sys, "argv", ["wisos-welcome", "--first"]), mock.patch.object(welcome, "screens", side_effect=RuntimeError):
            self.assertRaises(RuntimeError, welcome.main)
            self.assertFalse((Path(home) / "wisos/welcome-done").exists())

    def aside(self, cards, answers, inside=lambda: None):
        """The lines KDE's window manager gets, with this hardware."""
        with mock.patch.object(welcome.glob, "glob", return_value=cards), mock.patch.object(welcome, "kwin", side_effect=answers) as kwin:
            try:
                with welcome.android_aside():
                    inside()
            except SystemExit:
                pass
        return [call[0][0] for call in kwin.call_args_list]

    def test_android_steps_aside_and_comes_back_without_a_graphics_card(self):
        away, back = self.aside([], ['["{one}"]', "1"])
        self.assertIn("minimized = true", away)
        self.assertIn('["{one}"].includes', back)
        self.assertIn("minimized = false", back)

    def test_android_comes_back_when_the_program_is_ended(self):
        self.assertEqual(len(self.aside([], ['["{one}"]', "1"], lambda: sys.exit(1))), 2)

    def test_android_stays_with_a_graphics_card_or_when_it_is_not_open(self):
        self.assertEqual(self.aside(["/dev/dri/renderD128"], []), [])
        self.assertEqual(len(self.aside([], ["[]"])), 1)

    def test_the_size_can_be_tried_when_the_window_manager_is_silent(self):
        tried = []
        self.aside([], [RuntimeError("silent")], lambda: tried.append(1))
        self.assertEqual(tried, [1])

    def test_privacy_shows_what_was_chosen_before(self):
        """Opened again, "OK" must not turn on what the user had turned off."""
        now = {"UseRecent": "false", "KeepClipboardContents": "true"}
        for stored, ticks in ((now, ("off", "on")), ({}, ("on", "off"))):
            asked = []
            with mock.patch.object(welcome, "run", lambda *c, **_: SimpleNamespace(stdout=stored.get(c[-1], "") + "\n", returncode=0)), \
                    mock.patch.object(welcome, "ask", lambda *q: asked.extend(q)):
                welcome.choose_privacy()
            self.assertEqual((asked[asked.index("recent") + 2], asked[asked.index("copied") + 2]), ticks)

    def test_privacy_answers_are_saved(self):
        saved = " | ".join(self.answer(welcome.choose_privacy, "copied"))
        self.assertIn("UseRecent false", saved)
        self.assertIn("what-to-remember 2", saved)
        self.assertIn("KeepClipboardContents true", saved)


if __name__ == "__main__":
    unittest.main()
