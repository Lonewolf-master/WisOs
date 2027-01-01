#!/usr/bin/env python3
"""The move to the next Debian: which sources change, and when it refuses."""
import sys
import tempfile
import unittest
from importlib.machinery import SourceFileLoader
from importlib.util import module_from_spec, spec_from_loader
from pathlib import Path
from unittest import mock

sys.dont_write_bytecode = True
loader = SourceFileLoader("next_version", str(Path(__file__).resolve().parent.parent / "files/usr/lib/wisos/next-version"))
tool = module_from_spec(spec_from_loader("next_version", loader))
loader.exec_module(tool)


class NextVersion(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.folder = Path(folder.name)

    def test_nothing_is_offered_before_we_tested_it(self):
        with mock.patch.object(tool, "NEXT", self.folder / "none"):
            self.assertEqual(tool.reasons(), ["There is no newer main version yet."])

    def test_sources(self):
        for name in ("sources.list.d", "preferences.d"):
            (self.folder / name).mkdir()
        files = {"sources.list": "deb http://deb.debian.org/debian trixie main\ndeb http://security.debian.org/debian-security trixie-security main\n",
                 "sources.list.d/stranger.list": "deb https://example.org/apt trixie main\n",
                 "sources.list.d/wisos.sources": "URIs: https://example.net/wisos\nSuites: ./\n",
                 "preferences.d/backports": "Pin: release n=trixie-backports\n"}
        for name, text in files.items():
            (self.folder / name).write_text(text)
        tool.switch(self.folder, "trixie", "forky")
        self.assertEqual((self.folder / "sources.list").read_text(), files["sources.list"].replace("trixie", "forky"))
        self.assertTrue((self.folder / "sources.list.d/stranger.list.off").exists())
        self.assertFalse((self.folder / "sources.list.d/stranger.list").exists())
        self.assertTrue((self.folder / "sources.list.d/wisos.sources").exists())
        self.assertIn("n=forky-backports", (self.folder / "preferences.d/backports").read_text())
        (self.folder / "sources.list").unlink()
        self.assertRaises(tool.Problem, tool.switch, self.folder, "trixie", "forky")

    def test_the_reason_is_named(self):
        why = tool.cause("Setting up x\ndpkg: error processing package grub-pc (--configure):\n", "W: twice\nE: dpkg returned an error code (1)\n")
        self.assertEqual(why, "dpkg: error processing package grub-pc (--configure):\nE: dpkg returned an error code (1)")
        self.assertEqual(tool.cause("", ""), "no reason given")

    def test_packagekit_cannot_cancel_it(self):
        # PackageKit deletes /system-update, and systemd accepts both places.
        self.assertEqual(str(tool.MARK), "/etc/system-update")
        for unit in (Path(tool.__file__).parents[2] / "lib/systemd/system").glob("wisos-next-version*.service"):
            self.assertNotRegex(unit.read_text(), r"[\s!]/system-update", unit.name)

    def test_a_power_cut_leaves_the_old_system(self):
        started = self.folder / "started.json"
        started.write_text('{"from": "trixie", "to": "forky", "picture": "x"}')
        repair = mock.Mock(Problem=tool.Problem)
        with mock.patch.multiple(tool, PLACE=self.folder, newest_picture=lambda: (repair, []), clean_up=mock.DEFAULT,
                                 install_in_copy=mock.DEFAULT, renew_starter=mock.DEFAULT, finish=mock.DEFAULT) as used:
            tool.apply(restart=False)
            used["clean_up"].assert_called_once()
            used["install_in_copy"].assert_not_called()
            self.assertIn("Nothing was changed", used["finish"].call_args.args[0])
            # After the change of places only the starter is left to do.
            started.write_text('{"changed": true}')
            tool.apply(restart=False)
            used["renew_starter"].assert_called_once()
            used["install_in_copy"].assert_not_called()
            self.assertEqual(used["finish"].call_args.args[0], "done")

    def test_battery(self):
        def part(name, **files):
            (self.folder / name).mkdir()
            for file, text in files.items():
                (self.folder / name / file).write_text(text + "\n")
        self.assertFalse(tool.on_battery(self.folder))
        part("mouse", type="Battery", scope="Device")
        self.assertFalse(tool.on_battery(self.folder))
        part("BAT0", type="Battery")
        self.assertTrue(tool.on_battery(self.folder))
        part("AC", type="Mains", online="1")
        self.assertFalse(tool.on_battery(self.folder))


if __name__ == "__main__":
    unittest.main()
