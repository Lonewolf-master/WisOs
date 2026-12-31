#!/usr/bin/env python3
"""Moving in from Windows: nothing on the Windows disk changes, nothing here is replaced."""
import json
import os
import sys
import tempfile
import unittest
from importlib.machinery import SourceFileLoader
from importlib.util import module_from_spec, spec_from_loader
from pathlib import Path
from unittest import mock

sys.dont_write_bytecode = True
loader = SourceFileLoader("move_in", str(Path(__file__).resolve().parent.parent / "files/usr/bin/wisos-move-in"))
tool = module_from_spec(spec_from_loader("move_in", loader))
loader.exec_module(tool)


class MoveIn(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.windows, self.home = Path(folder.name) / "c", Path(folder.name) / "home"
        self.ada = self.windows / "Users/Ada"
        for name, text in (("Documents/Work/plan.docx", "plan"), ("Documents/desktop.ini", "x"), ("Pictures/a.jpg", "picture"),
                           ("AppData/secret", "x")):
            (self.ada / name).parent.mkdir(parents=True, exist_ok=True)
            (self.ada / name).write_text(text)
        (self.windows / "Users/Public/Documents").mkdir(parents=True)
        (self.ada / "Documents/My Music").symlink_to(self.ada)  # Windows has such circles
        patch = mock.patch.object(tool, "own", lambda kind: self.home / kind)
        patch.start()
        self.addCleanup(patch.stop)

    def test_only_people(self):
        self.assertEqual([one.name for one in tool.people(self.windows)], ["Ada"])
        self.assertEqual(tool.people(self.home), [])

    def test_copy(self):
        before = sorted((str(one), one.lstat().st_mtime_ns) for one in self.windows.rglob("*"))
        plan = tool.make_plan(self.ada, ["Documents", "Pictures"])
        self.assertEqual(sorted(str(target.relative_to(self.home)) for _, target, _ in plan),
                         ["DOCUMENTS/From Windows/Work/plan.docx", "PICTURES/From Windows/a.jpg"])
        self.assertEqual(tool.copy(plan), [])
        self.assertEqual((self.home / "DOCUMENTS/From Windows/Work/plan.docx").read_text(), "plan")
        self.assertEqual(before, sorted((str(one), one.lstat().st_mtime_ns) for one in self.windows.rglob("*")))

    def test_nothing_is_replaced_and_a_second_try_goes_on(self):
        plan = tool.make_plan(self.ada, ["Documents"])
        mine = self.home / "DOCUMENTS/From Windows/Work/plan.docx"
        mine.parent.mkdir(parents=True)
        mine.write_text("mine")  # as long as the other one
        os.utime(mine, (1, 1))
        for _ in range(2):
            tool.copy(plan)
            self.assertEqual(mine.read_text(), "mine")
        self.assertEqual((mine.parent / "plan (2).docx").read_text(), "plan")
        self.assertEqual(len(list(mine.parent.iterdir())), 2)

    @unittest.skipIf(os.geteuid() == 0, "root can read everything")
    def test_unreadable_files_are_named(self):
        (self.ada / "Pictures/a.jpg").chmod(0)
        failed = tool.copy(tool.make_plan(self.ada, ["Pictures", "Documents"]))
        self.assertEqual(len(failed), 1)
        self.assertIn("a.jpg", failed[0])
        self.assertEqual(list(self.home.rglob("*.part")), [])

    def test_bookmarks(self):
        file = self.ada / tool.BROWSERS["Edge"] / "Default/Bookmarks"
        file.parent.mkdir(parents=True)
        file.write_text(json.dumps({"roots": {"bar": {"type": "folder", "name": "Bar", "children": [
            {"type": "url", "name": "A <b>", "url": "https://example.org/?a=1&b=2"}, {"type": "url", "name": "bad", "url": "javascript:alert(1)"}]},
            "sync": "1"}}))
        page = tool.page(tool.bookmarks(self.ada)["Edge"])
        self.assertIn('HREF="https://example.org/?a=1&amp;b=2">A &lt;b&gt;</A>', page)
        self.assertNotIn("javascript", page)


if __name__ == "__main__":
    unittest.main()
