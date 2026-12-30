#!/usr/bin/env python3
"""The Windows setup command: refuses early, in plain words, and changes nothing in a dry run."""
import importlib.machinery
import importlib.util
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

sys.dont_write_bytecode = True  # no cache files in the image folder
TOOL = Path(__file__).resolve().parent.parent / "os/config/includes.chroot/usr/local/bin/setup-windows-apps"
loader = importlib.machinery.SourceFileLoader("setup_windows_apps", str(TOOL))
module = importlib.util.module_from_spec(importlib.util.spec_from_loader(loader.name, loader))
loader.exec_module(module)


class Setup(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name)
        (self.root / "bin").mkdir()
        for tool in ("podman", "podman-compose", "xfreerdp3", "newuidmap", "winpodx"):
            (self.root / "bin" / tool).write_text(f"#!/bin/sh\necho {tool} >>{self.root}/calls\n")
            (self.root / "bin" / tool).chmod(0o755)
        self.disc = self.root / "Win11.iso"
        self.disc.write_bytes(bytes(32769) + b"CD001" + bytes(100))
        (self.root / "kvm").touch()

    def dry(self, file=None, **changes):
        return subprocess.run([TOOL, "install", file or self.disc, "--dry-run"], capture_output=True, text=True, timeout=20, env={
            **os.environ, "PATH": f"{self.root}/bin:/usr/bin:/bin", "HOME": str(self.root), "XDG_DATA_HOME": str(self.root / "data"),
            "WISOS_KVM": str(self.root / "kvm"), "WISOS_ROOM": "1", **changes})

    def test_a_dry_run_changes_nothing(self):
        done = self.dry()
        self.assertEqual(done.returncode, 0, done.stderr)
        self.assertIn("would do: trim", done.stdout)
        self.assertFalse((self.root / "data").exists())
        self.assertFalse((self.root / "calls").exists())

    def refused(self, words, **changes):
        done = self.dry(**changes)
        self.assertEqual(done.returncode, 1)
        self.assertIn(words, done.stderr)

    def test_a_wrong_file_is_refused(self):
        (self.root / "page.iso").write_text("<html>")
        self.refused("not a Windows installer", file=self.root / "page.iso")
        self.refused("cannot be opened", file=self.root / "missing.iso")

    def test_missing_virtualization_is_explained(self):
        self.refused("BIOS or UEFI", WISOS_KVM="/nowhere")
        (self.root / "kvm").chmod(0)
        if os.geteuid():
            self.refused("no access to virtualization")

    def test_a_full_disk_and_a_missing_part_are_explained(self):
        self.refused("30 GB of free space", WISOS_ROOM=str(10 ** 18))
        (self.root / "bin/podman-compose").unlink()
        self.refused("missing: podman-compose", PATH=str(self.root / "bin") + ":" + os.path.dirname(os.path.realpath("/usr/bin/env")) if not Path("/usr/bin/podman-compose").exists() else str(self.root / "bin"))

    def test_the_pc_keeps_enough_for_itself(self):
        for memory, threads in ((7.5, 4), (15.5, 8), (31, 12), (62, 32)):
            windows, share = module.plan(memory, threads)
            self.assertLessEqual(windows, max(4, memory / 2))
            self.assertLessEqual(share, max(2, threads // 2))

    def test_windows_uses_the_users_own_folders(self):
        names = {"DOCUMENTS": "L'été", "PICTURES": "Bilder/Meine", "DOWNLOAD": "", "MUSIC": "/srv/music"}

        def answer(words, **_):
            name = names.get(words[1])
            return mock.Mock(stdout=f"{name if name and name[0] == '/' else self.root / (name or '')}\n")
        sent = []
        with mock.patch.dict(os.environ, {"HOME": str(self.root)}), mock.patch.object(module.subprocess, "run", side_effect=answer), \
                mock.patch.object(module, "inside", side_effect=lambda script: sent.append(script)):
            found = module.own_folders()
            module.share_folders()
        self.assertEqual(found["Personal"], "\\\\tsclient\\home\\L'été")
        self.assertEqual(found["My Pictures"], "\\\\tsclient\\home\\Bilder\\Meine")
        # No answer for this one: the usual name. Outside the home folder: left alone.
        self.assertEqual(found["{374DE290-123F-4565-9164-39C4925E467B}"], "\\\\tsclient\\home\\Downloads")
        self.assertNotIn("My Music", found)
        self.assertTrue((self.root / "Downloads").is_dir())
        self.assertNotIn("été", sent[0])
        self.assertIn(r"PSModulePath -Value '%USERPROFILE%\Documents", sent[0])  # or PowerShell finds no command


if __name__ == "__main__":
    unittest.main()
