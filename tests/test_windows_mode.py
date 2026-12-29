#!/usr/bin/env python3
"""The Windows mode window's helper: finds the download and never loses a ready Windows."""
import json
import os
import subprocess
import tempfile
import time
import unittest
from pathlib import Path

TOOL = Path(__file__).resolve().parent.parent / "os/config/includes.chroot/usr/lib/wistos/windows-mode"


class WindowsMode(unittest.TestCase):
    spare = 1

    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name)
        self.downloads = self.root / "home/Downloads"
        self.windows = self.root / "data/wistos/windows"
        for place in (self.downloads, self.root / "bin", self.root / "run", self.windows):
            place.mkdir(parents=True)
        self.program("wistos-hwcheck", "exit 0")
        self.program("systemctl", f'echo "$*" >>{self.root}/calls; [[ "$*" != *is-active* ]] || cat {self.root}/active 2>/dev/null')
        self.program("systemd-run", f'echo "run $*" >>{self.root}/calls')
        self.program("wistos-windows", f'echo "windows $* asked=$WISTOS_ASKED" >>{self.root}/calls')
        self.program("xdg-open", f'echo "open $*" >>{self.root}/calls')
        self.program("xdg-user-dir", f"echo {self.downloads}")

    def program(self, name, body):
        (self.root / "bin" / name).write_text(f"#!/bin/bash\n{body}\n")
        (self.root / "bin" / name).chmod(0o755)

    def tool(self, *words, code=0):
        done = subprocess.run([TOOL, *words], capture_output=True, text=True, timeout=20, env={
            **os.environ, "PATH": f"{self.root}/bin:{os.environ['PATH']}", "HOME": str(self.root / "home"),
            "XDG_DATA_HOME": str(self.root / "data"), "XDG_RUNTIME_DIR": str(self.root / "run"),
            "WISTOS_SMALLEST_ISO": "40000", "WISTOS_SPARE": str(self.spare)})
        self.assertEqual(done.returncode, code, done.stderr)
        return done.stdout

    def state(self):
        return json.loads(self.tool("state"))

    def calls(self):
        return (self.root / "calls").read_text() if (self.root / "calls").exists() else ""

    def disc(self, name, size=50000, age=60, mark=b"CD001"):
        file = self.downloads / name
        data = bytearray(size)
        data[32769:32769 + len(mark)] = mark
        file.write_bytes(data)
        os.utime(file, (time.time() - age, time.time() - age))
        return file

    def find(self):
        """What it would install, whatever the free space here is."""
        self.tool("begin")
        lines = [line for line in self.calls().splitlines() if line.startswith("run ")]
        (self.root / "calls").unlink(missing_ok=True)
        return lines[-1].split(" work ")[1] if lines else ""

    def test_only_a_finished_windows_11_file_is_used(self):
        self.disc("linuxmint.iso")
        self.disc("Win11_Arm64.iso")
        self.disc("Win10_22H2_English_x64.iso")
        self.disc("Win11_small.iso", size=39000)
        self.disc("Win11_copying.iso", age=0)
        self.disc("Win11_web_page.iso", mark=b"<html")
        self.assertEqual(self.find(), "")
        old, new = self.disc("Win11_24H2 (1).iso", age=900), self.disc("Win11_25H2_English_x64.iso", age=30)
        self.assertEqual(self.find(), str(new))
        new.unlink()
        self.assertEqual(self.find(), str(old))

    def test_a_blocked_pc_gets_the_reason(self):
        self.program("wistos-hwcheck", "echo 'needs 14.5 GiB RAM, found 7.5'; exit 2")
        self.assertEqual(self.state()["why"], "needs 14.5 GiB RAM, found 7.5")

    def test_a_full_disk_is_explained(self):
        self.spare = 10 ** 18
        self.assertIn("70 GB of free space", self.state()["why"])

    def test_a_running_download_is_shown_and_an_old_one_is_not(self):
        (self.downloads / "Unconfirmed 1.crdownload").write_bytes(b"x" * 5000)
        self.assertEqual(self.state()["downloading"], 5000)
        os.utime(self.downloads / "Unconfirmed 1.crdownload", (1, 1))
        self.assertEqual(self.state()["downloading"], 0)

    def test_pages_follow_what_is_true(self):
        (self.root / "active").write_text("active\n")
        self.assertEqual(self.state()["page"], "prepare")
        (self.windows / "disk.qcow2").write_text("x")
        self.assertEqual(self.state()["page"], "install")
        (self.root / "active").write_text("inactive\n")
        self.assertEqual(self.state()["page"], "stopped")
        (self.windows / "setup.log").write_text("wistos-ready\n")
        self.assertEqual(self.state()["page"], "done")

    def test_a_failure_reaches_the_window(self):
        self.program("wistos-windows", "echo 'first line' >&2; echo 'This disc is not a Windows installer.' >&2; exit 1")
        self.tool("work", "/some/file.iso", code=1)
        self.assertEqual(self.state()["problem"], "This disc is not a Windows installer.")

    def test_cancelling_never_removes_a_ready_windows(self):
        (self.windows / "disk.qcow2").write_text("x")
        self.tool("stop")
        self.assertIn("windows remove asked=1", self.calls())
        (self.root / "calls").unlink()
        (self.windows / "setup.log").write_text("wistos-ready\n")
        self.tool("stop")
        self.assertNotIn("remove", self.calls())

    def test_the_page_is_microsofts_own(self):
        self.tool("page")
        self.assertIn("open https://www.microsoft.com/software-download/windows11", self.calls())


if __name__ == "__main__":
    unittest.main()
