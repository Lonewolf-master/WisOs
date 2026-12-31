#!/usr/bin/env python3
"""The reminder comes in time, and never without a reason."""
import os
import sys
import tempfile
import unittest
from datetime import date, datetime, timedelta
from importlib.machinery import SourceFileLoader
from importlib.util import module_from_spec, spec_from_loader
from pathlib import Path

sys.dont_write_bytecode = True
FILES = Path(__file__).resolve().parent.parent / "files"
loader = SourceFileLoader("reminder", str(FILES / "usr/lib/wisos/update-reminder"))
tool = module_from_spec(spec_from_loader("reminder", loader))
loader.exec_module(tool)


class Reminder(unittest.TestCase):
    def kinds(self, today, updated=0):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            for name in ("usr/share/wisos/support.json", "var/lib/apt/lists/security.debian.org_dists_trixie-security_InRelease"):
                (root / name).parent.mkdir(parents=True, exist_ok=True)
            (root / "usr/share/wisos/support.json").write_text((FILES / "usr/share/wisos/support.json").read_text())
            stamp = root / "var/lib/apt/lists/security.debian.org_dists_trixie-security_InRelease"
            stamp.touch()
            moment = (datetime.fromisoformat(f"{today}T12:00") - timedelta(days=updated)).timestamp()
            os.utime(stamp, (moment, moment))
            return [kind for kind, _, _ in tool.reminders(root, date.fromisoformat(today))]

    def test_told_after_the_move(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            self.assertEqual(tool.moved(root), [])
            (root / "home").mkdir()
            for result, title in (("done", "The new WisOs is installed"), ("failed\napt-get failed: x", "The new WisOs was not installed")):
                (root / "home/.wisos-next-version").write_text(f"2028-01-02 03:04\n{result}\n")
                self.assertEqual([one[:2] for one in tool.moved(root)], [("moved-202801020304", title)])

    def test_support(self):
        for today, kinds in (("2027-01-01", []), ("2028-08-08", []), ("2028-08-09", ["full"]), ("2030-01-02", ["end"]), ("2030-07-01", ["end"])):
            self.assertEqual(self.kinds(today), kinds, today)

    def test_late_updates(self):
        self.assertEqual(self.kinds("2027-01-01", 29), [])
        self.assertEqual(self.kinds("2027-01-01", 45), ["late"])


if __name__ == "__main__":
    unittest.main()
