#!/usr/bin/env python3
"""Earlier versions of files: which are shown, and that going back loses nothing."""
import importlib.util
import os
import sys
import tempfile
import unittest
from importlib.machinery import SourceFileLoader
from pathlib import Path
from unittest import mock

sys.dont_write_bytecode = True
TOOL = Path(__file__).resolve().parent.parent / "os/config/includes.chroot/usr/lib/wisos/earlier"
loader = SourceFileLoader("earlier", str(TOOL))
earlier = importlib.util.module_from_spec(importlib.util.spec_from_loader("earlier", loader))
loader.exec_module(earlier)


class Earlier(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        home = Path(folder.name).resolve()
        for name, value in (("HOME", home), ("KEPT", home / ".snapshots")):
            change = mock.patch.object(earlier, name, value)
            change.start()
            self.addCleanup(change.stop)
        self.file = home / "ada/letter.txt"
        self.write(self.file, "now", 500)
        for number, text, when in ((1, "one", 100), (2, "one", 100), (3, "three", 300), (10, "now", 500)):
            self.write(earlier.KEPT / str(number) / "snapshot/ada/letter.txt", text, when)
            (earlier.KEPT / str(number) / "info.xml").write_text(f"<snapshot><date>2026-12-{number:02} 10:00:00</date></snapshot>")

    def write(self, file, text, when):
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_text(text)
        os.utime(file, (when, when))

    def trash(self, code=0):
        def run(words, **_):
            if code == 0:
                Path(words[-1]).rename(self.file.with_name("trashed"))
            return mock.Mock(returncode=code)
        return mock.patch.object(earlier.subprocess, "run", side_effect=run)

    def test_only_versions_that_differ_newest_first(self):
        found = earlier.versions(self.file)
        self.assertEqual([number for number, _, _ in found], [3, 2])
        self.assertEqual(found[0][1].astimezone(earlier.datetime.timezone.utc).day, 3)

    def test_a_deleted_file_is_still_found(self):
        self.file.unlink()
        self.assertEqual([number for number, _, _ in earlier.versions(self.file)], [10, 3, 2])

    def test_going_back_keeps_todays_file(self):
        with self.trash():
            earlier.back(self.file, earlier.versions(self.file)[0][2])
        self.assertEqual(self.file.read_text(), "three")
        self.assertEqual(self.file.with_name("trashed").read_text(), "now")

    def test_nothing_changes_when_the_wastebasket_fails(self):
        with self.trash(1), self.assertRaises(earlier.Problem):
            earlier.back(self.file, earlier.versions(self.file)[0][2])
        self.assertEqual(self.file.read_text(), "now")
        self.assertEqual([one.name for one in self.file.parent.iterdir()], ["letter.txt"])

    def test_a_folder_is_never_replaced(self):
        with self.assertRaises(earlier.Problem):
            earlier.back(self.file.parent, earlier.KEPT / "3/snapshot/ada")

    def test_other_places_are_explained(self):
        for place in ("/etc/passwd", earlier.KEPT / "3/snapshot/ada/letter.txt", self.file.parent / "../../../etc/passwd"):
            with self.assertRaisesRegex(earlier.Problem, "home folder"):
                earlier.versions(Path(place))
        with mock.patch.object(earlier, "KEPT", self.file.parent / "none"), self.assertRaisesRegex(earlier.Problem, "installed WisOs"):
            earlier.versions(self.file)


if __name__ == "__main__":
    unittest.main()
