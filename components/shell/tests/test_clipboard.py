import importlib.machinery
import importlib.util
import json
import sys
import tempfile
import unittest
from pathlib import Path

sys.dont_write_bytecode = True
TOOL = Path(__file__).resolve().parent.parent / "files/usr/bin/wisos-clipboard"
loader = importlib.machinery.SourceFileLoader("clipboard", str(TOOL))
clipboard = importlib.util.module_from_spec(importlib.util.spec_from_loader("clipboard", loader))
loader.exec_module(clipboard)


class Clipboard(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.file = Path(folder.name) / "wisos/clipboard.json"
        self.allowed = False

    def memory(self):
        return clipboard.Memory(self.file, lambda: self.allowed)

    def test_newest_first_and_each_text_once(self):
        memory = self.memory()
        for text in ("one", "two", "one", "  "):
            memory.add(text)
        self.assertEqual(memory.texts, ["one", "two"])

    def test_it_does_not_grow_without_end(self):
        memory = self.memory()
        for i in range(50):
            memory.add(str(i))
        memory.add("x" * (clipboard.LONGEST + 1))
        self.assertEqual((len(memory.texts), memory.texts[0]), (clipboard.MOST, "49"))

    def test_nothing_reaches_the_disk_without_a_yes(self):
        self.memory().add("private")
        self.assertFalse(self.file.exists())

    def test_with_a_yes_it_stays_and_only_for_this_user(self):
        self.allowed = True
        self.memory().add("kept")
        self.assertEqual(self.file.stat().st_mode & 0o777, 0o600)
        self.assertEqual(self.memory().texts, ["kept"])

    def test_a_later_no_and_forgetting_both_remove_the_file(self):
        self.allowed = True
        memory = self.memory()
        memory.add("kept")
        memory.forget()
        self.assertFalse(self.file.exists())
        memory.add("kept")
        self.allowed = False
        memory.add("more")
        self.assertFalse(self.file.exists())

    def test_a_secret_is_not_offered_again(self):
        memory = self.memory()
        memory.add("before")
        memory.secret()
        self.assertEqual((memory.last, memory.texts), (None, ["before"]))

    def test_a_damaged_file_does_no_harm(self):
        self.allowed = True
        self.file.parent.mkdir()
        for bad in ("{", "3", json.dumps([1, "good"])):
            self.file.write_text(bad)
            self.assertEqual(self.memory().texts, ["good"] if "good" in bad else [])


if __name__ == "__main__":
    unittest.main()
