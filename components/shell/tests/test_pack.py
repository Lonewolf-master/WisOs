#!/usr/bin/env python3
"""Packing and unpacking: nothing is replaced, nothing lands outside, nothing half stays."""
import io
import json
import os
import shutil
import subprocess
import tarfile
import tempfile
import unittest
import zipfile
from pathlib import Path

HERE = Path(__file__).resolve().parents[3]


@unittest.skipUnless(shutil.which("cargo") and shutil.which("bsdtar"), "needs Rust and bsdtar (libarchive-tools)")
class Pack(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        folder = tempfile.TemporaryDirectory()
        cls.addClassCleanup(folder.cleanup)
        subprocess.run([HERE / "components/engine/build.sh", folder.name], check=True, capture_output=True)
        cls.tool = Path(folder.name) / "usr/lib/wisos/shell-pack"

    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.box = Path(folder.name).resolve()

    def run_it(self, *words, password=b""):
        done = subprocess.run([self.tool, *map(str, words)], input=password, capture_output=True, timeout=30, start_new_session=True, check=False)
        return done.returncode, done.stdout.decode().strip()

    def hidden(self):
        return [one.name for one in self.box.rglob(".wisos-*")]

    def test_there_and_back(self):
        (self.box / "My things").mkdir()
        (self.box / "My things/été [1]*.txt").write_text("one")
        (self.box / "-rf").write_text("two")
        (self.box / "@c.tar").write_text("three")
        for end in (".zip", ".tar.gz", ".7z", ".tar.xz"):
            code, made = self.run_it("make", self.box / f"All{end}", self.box / "My things", self.box / "-rf", self.box / "@c.tar")
            self.assertEqual((code, made), (0, f"{self.box}/All{end}"))
            code, text = self.run_it("list", made)
            names = {one["name"] for one in json.loads(text)["items"]}
            self.assertLessEqual({"My things", "-rf", "@c.tar"}, names, end)
            goal = self.box / f"out{end}"
            goal.mkdir()
            self.assertEqual(self.run_it("take", made, goal), (0, f"{goal}/All"))
            self.assertEqual(((goal / "All/My things/été [1]*.txt").read_text(), (goal / "All/-rf").read_text()), ("one", "two"))
        self.assertEqual(self.hidden(), [])

    def test_nothing_is_replaced(self):
        (self.box / "a.txt").write_text("mine")
        with zipfile.ZipFile(self.box / "p.zip", "w") as one:
            one.writestr("a.txt", "theirs")
        self.assertEqual(self.run_it("take", self.box / "p.zip", self.box), (0, f"{self.box}/a (1).txt"))
        self.assertEqual(self.run_it("make", self.box / "p.zip", self.box / "a.txt"), (0, f"{self.box}/p (1).zip"))
        self.assertEqual((self.box / "a.txt").read_text(), "mine")

    def test_only_what_was_chosen(self):
        with zipfile.ZipFile(self.box / "p.zip", "w") as one:
            for name in ("a*.txt", "ab.txt", "d/c.txt"):
                one.writestr(name, name)
        goal = self.box / "out"
        goal.mkdir()
        self.assertEqual(self.run_it("take", self.box / "p.zip", goal, "a*.txt")[0], 0)
        self.assertEqual([one.name for one in goal.iterdir()], ["a*.txt"])

    def test_nothing_lands_outside(self):
        goal = self.box / "deep/out"
        goal.mkdir(parents=True)
        for number, (name, link) in enumerate((("../../gone.txt", None), (f"{self.box}/gone.txt", None), ("way/gone.txt", str(self.box)))):
            packed = self.box / f"{number}.tar"
            with tarfile.open(packed, "w") as one:
                if link:
                    way = tarfile.TarInfo("way")
                    way.type, way.linkname = tarfile.SYMTYPE, link
                    one.addfile(way)
                info = tarfile.TarInfo(name)
                info.size = 1
                one.addfile(info, io.BytesIO(b"x"))
            self.run_it("take", packed, goal)
            self.assertFalse((self.box / "gone.txt").exists(), name)
        self.assertEqual(self.hidden(), [])

    def test_damaged_leaves_nothing(self):
        (self.box / "big.bin").write_bytes(os.urandom(200_000))
        self.run_it("make", self.box / "p.tar.gz", self.box / "big.bin")
        data = (self.box / "p.tar.gz").read_bytes()
        (self.box / "half.tar.gz").write_bytes(data[:90_000])
        goal = self.box / "out"
        goal.mkdir()
        self.assertEqual(self.run_it("take", self.box / "half.tar.gz", goal), (1, ""))
        self.assertEqual(list(goal.iterdir()), [])
        self.assertEqual(self.run_it("list", self.box / "big.bin")[0], 1)
        self.assertEqual(self.run_it("make", self.box / "x.txt", self.box / "big.bin")[0], 2)

    @unittest.skipUnless(shutil.which("7z"), "7z makes the locked file for this test")
    def test_password(self):
        (self.box / "secret.txt").write_text("hidden words")
        subprocess.run(["7z", "a", "-tzip", "-pgood", self.box / "l.zip", self.box / "secret.txt"], stdout=subprocess.DEVNULL, check=True)
        goal = self.box / "out"
        goal.mkdir()
        for wrong in (b"", b"bad\n"):
            self.assertEqual(self.run_it("take", self.box / "l.zip", goal, password=wrong)[0], 3)
            self.assertEqual(list(goal.iterdir()), [])
        self.assertEqual(self.run_it("take", self.box / "l.zip", goal, password=b"good\n")[0], 0)
        self.assertEqual((goal / "secret.txt").read_text(), "hidden words")

    def test_the_menu_of_files(self):
        """"Pack as ZIP" and "Unpack here", and what the user is told."""
        tools = self.box / "tools"
        tools.mkdir()
        for name in ("notify-send", "wisos-program"):
            (tools / name).write_text(f'#!/bin/bash\necho "{name} $*" >>{self.box}/told\n')
            (tools / name).chmod(0o755)
        env = {**os.environ, "PATH": f"{tools}:{os.environ['PATH']}", "WISOS_PACK": str(self.tool)}
        menu = lambda *words: subprocess.run([HERE / "components/shell/files/usr/bin/wisos-pack", *map(str, words)], env=env, timeout=30, check=False).returncode
        here = self.box / "Holiday"
        here.mkdir()
        for name in ("one.txt", "two.txt"):
            (here / name).write_text(name)
        self.assertEqual((menu("zip", here / "one.txt"), menu("zip", here / "one.txt", here / "two.txt")), (0, 0))
        self.assertEqual(sorted(one.name for one in here.iterdir()), ["Holiday.zip", "one.txt", "one.zip", "two.txt"])
        self.assertEqual(menu("here", here / "Holiday.zip"), 0)
        self.assertEqual((here / "Holiday/two.txt").read_text(), "two.txt")
        self.assertEqual((menu("here", here / "one.txt"), menu("other", here), menu("here")), (1, 2, 2))
        self.assertIn("one.txt may be damaged", (self.box / "told").read_text())


if __name__ == "__main__":
    unittest.main()
