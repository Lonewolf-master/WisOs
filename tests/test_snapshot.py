#!/usr/bin/env python3
"""Snapshots before updates: when they are made and which old ones go."""
import subprocess
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parent.parent / "os/config/includes.chroot/usr/lib/wistos/snapshot"
LIST = """Num     Name                 Tags  Description
------------------------------------------------------------------------------
0    >  2026-12-01_10-00-00  O     WistOS: before a change to programs
1    >  2026-12-02_10-00-00  O     my own, before the big change
2    >  2026-12-03_10-00-00  O     WistOS: before a change to programs
3    >  2026-12-04_10-00-00  O     WistOS: before a change to programs
4    >  2026-12-05_10-00-00  O     WistOS: before a change to programs
5    >  2026-12-06_10-00-00  O     WistOS: before a change to programs
6    >  2026-12-07_10-00-00  O     WistOS: before a change to programs
7    >  2026-12-08_10-00-00  O     WistOS: before a change to programs
"""


class Snapshot(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name)
        (self.root / "list").write_text(LIST)
        self.program("timeshift", f'echo "$@" >>{self.root}/calls; if [[ "$1" == --list ]]; then cat {self.root}/list; fi')
        self.disk("btrfs", "/@")
        text = SCRIPT.read_text().replace("PATH=/usr/sbin", f"PATH={self.root}:/usr/sbin")
        text = text.replace("/run/", f"{self.root}/").replace("/etc/timeshift", f"{self.root}/etc")
        self.program("snapshot", text.partition("\n")[2])

    def program(self, name, body):
        (self.root / name).write_text(f"#!/bin/bash\n{body}\n")
        (self.root / name).chmod(0o755)

    def disk(self, kind, folder):
        self.program("findmnt", f'case "$*" in *FSTYPE*) echo {kind};; *FSROOT*) echo {folder};; *UUID*) echo abc-1;; *) echo /dev/vda2;; esac')

    def run_it(self, *words):
        subprocess.run([self.root / "snapshot", *words], check=True)
        calls = self.root / "calls"
        return calls.read_text() if calls.exists() else ""

    def test_the_newest_five_stay_and_the_users_own_too(self):
        calls = self.run_it()
        gone = [line.split("--snapshot ")[1] for line in calls.splitlines() if line.startswith("--delete")]
        self.assertEqual(gone, ["2026-12-01_10-00-00", "2026-12-03_10-00-00"])
        self.assertIn('"btrfs_mode": "true"', (self.root / "etc/timeshift.json").read_text())

    def test_one_update_makes_one_snapshot(self):
        self.run_it()
        self.assertEqual(self.run_it().count("--create"), 1)
        self.assertEqual(self.run_it("asked for by hand").count("--create"), 2)

    def test_other_disks_and_the_live_preview_are_left_alone(self):
        for kind, folder in (("ext4", "/"), ("overlay", "/"), ("btrfs", "/")):
            self.disk(kind, folder)
            self.assertEqual(self.run_it(), "")


if __name__ == "__main__":
    unittest.main()
