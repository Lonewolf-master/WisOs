#!/usr/bin/env python3
"""The functions behind Wis Calculator, Notes and Monitor."""
import json
import os
import resource
import shutil
import signal
import subprocess
import tempfile
import time
import unittest
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

TOOLS = Path(__file__).resolve().parent.parent / "files/usr/lib/wisos"


@unittest.skipUnless(shutil.which("qalc"), "needs qalc")
class Sums(unittest.TestCase):
    def ask(self, text):
        return json.loads(subprocess.run([TOOLS / "shell-sum", text], capture_output=True, text=True, check=True).stdout)

    def ask_all(self, texts):
        with ThreadPoolExecutor(4) as several:
            return list(zip(texts, several.map(self.ask, texts)))

    def test_sums(self):
        sums = (("12*7", "84"), ("-5+3", "−2"), ("20% of 80", "16"), ("80 + 20%", "96"), ("80 − 25%", "60"), ("0.1+0.2", "0.3"), ("1,5 × 2", "3"),
                             ("1,000,000 ÷ 4", "250000"), ("√(16)", "4"), ("2^10", "1024"), ("sin(90)", "1"), ("5!", "120"), ("50%", "0.5"))
        for (text, result), (_, answer) in zip(sums, self.ask_all([one[0] for one in sums])):
            self.assertEqual(answer.get("result", "").replace(" ", ""), result, text)

    def test_units(self):
        self.assertTrue(self.ask("5 km to miles")["result"].startswith("3.10"), self.ask("5 km to miles"))
        self.assertTrue(self.ask("100 cm to m")["result"].startswith("1 m"))
        self.assertTrue(self.ask("100 EUR to USD")["money"])

    def test_what_is_no_sum(self):
        for text, answer in self.ask_all(("abc def", 'command("id")', "plot(x)", "hello", "", "5 +", "load(1)", "1; 2", "$(id)", "x" * 400)):
            self.assertIn("trouble", answer, text)
        self.assertEqual(self.ask("12/0")["trouble"], "zero")
        self.assertEqual(self.ask("12/0.5")["result"], "24")


class Notes(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.home = Path(folder.name)
        self.notes = self.home / "Notes"

    def run_tool(self, *words, text="", **more):
        return subprocess.run([TOOLS / "shell-notes", *words], input=text, capture_output=True, text=True, check=False,
                              env={**os.environ, "WISOS_NOTES": str(self.notes), "XDG_DATA_HOME": str(self.home)}, **more)

    def ask(self, *words, text=""):
        done = self.run_tool(*words, text=text)
        self.assertEqual(done.returncode, 0, done.stderr)
        return json.loads(done.stdout)

    def test_write_read_rename_bin(self):
        self.assertEqual(self.ask("list"), [])
        name = self.ask("new", "Shopping é")["name"]
        self.assertEqual(self.ask("new", "Shopping é")["name"], "Shopping é 2")
        stamp = self.ask("read", name)["stamp"]
        self.ask("write", name, stamp, text="milk\n- [ ] bread\n- [x] tea\n")
        self.assertEqual((self.notes / "Shopping é.md").read_text(), "milk\n- [ ] bread\n- [x] tea\n")
        self.assertEqual(next(one["open"] for one in self.ask("list") if one["name"] == name), 1)
        self.assertEqual(self.run_tool("rename", name, "Shopping é 2").returncode, 3)
        self.ask("rename", name, "Food")
        self.ask("bin", "Food")
        self.assertEqual((self.home / "Trash/files/Food.md").read_text()[:4], "milk")
        self.assertIn("Shopping", self.ask("list")[0]["name"])

    def test_two_writers_lose_nothing(self):
        self.ask("new", "a")
        stamp = self.ask("read", "a")["stamp"]
        time.sleep(0.02)
        (self.notes / "a.md").write_text("from elsewhere")
        self.assertEqual(self.ask("write", "a", stamp, text="mine")["name"], "a (mine)")
        self.assertEqual((self.notes / "a.md").read_text(), "from elsewhere")
        self.assertEqual((self.notes / "a (mine).md").read_text(), "mine")

    def test_no_room_keeps_the_old_note(self):
        self.ask("new", "a")
        self.ask("write", "a", self.ask("read", "a")["stamp"], text="old")
        stamp = self.ask("read", "a")["stamp"]

        def little():
            signal.signal(signal.SIGXFSZ, signal.SIG_IGN)
            resource.setrlimit(resource.RLIMIT_FSIZE, (100, 100))
        done = self.run_tool("write", "a", stamp, text="new" * 1000, preexec_fn=little)
        self.assertEqual(done.returncode, 4)
        self.assertEqual((self.notes / "a.md").read_text(), "old")
        self.assertEqual([one.name for one in self.notes.iterdir()], ["a.md"])

    def test_tasks(self):
        self.ask("new", "a")
        (self.notes / "a.md").write_text("x\n- [ ] one\n- [x] two")
        task = self.ask("tasks")[0]
        self.assertEqual((task["line"], task["text"], task["done"]), (1, "one", False))
        self.ask("tick", "a", "1", "one")
        self.ask("tick", "a", "2", "two")
        self.assertEqual((self.notes / "a.md").read_text(), "x\n- [x] one\n- [ ] two")
        self.assertEqual(self.run_tool("tick", "a", "0", "one").returncode, 3)

    def test_names_stay_in_the_folder(self):
        for name in ("../x", "", ".hidden", "a/b"):
            self.assertEqual(self.run_tool("new", name).returncode, 2, name)


@unittest.skipUnless(shutil.which("cargo"), "needs Rust")
class Tasks(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        folder = tempfile.TemporaryDirectory()
        cls.addClassCleanup(folder.cleanup)
        subprocess.run([TOOLS.parents[4] / "engine/build.sh", folder.name], check=True)
        cls.tool = Path(folder.name) / "usr/lib/wisos/shell-tasks"

    def test_watch_and_end(self):
        sleeper = subprocess.Popen(["sleep", "60"])
        self.addCleanup(sleeper.kill)
        with subprocess.Popen([self.tool, "watch", "0.2"], stdout=subprocess.PIPE, text=True) as watch:
            seen = json.loads(watch.stdout.readline())
            watch.stdout.close()
            self.assertEqual(watch.wait(5), 0)
        self.assertTrue(0 <= seen["cpu"] <= 100 and 0 < seen["memory"] < seen["room"])
        self.assertTrue(any(sleeper.pid in row["pids"] for row in seen["rows"]))
        self.assertEqual(subprocess.run([self.tool, "end", str(sleeper.pid)], check=False).returncode, 0)
        self.assertEqual(sleeper.wait(5), -signal.SIGTERM)

    def test_what_carries_the_system_stays(self):
        self.assertEqual(subprocess.run([self.tool, "force", "1"], check=False).returncode, 1)
        for words in ([], ["end"], ["end", "-1"], ["watch", "x"]):
            self.assertNotEqual(subprocess.run([self.tool, *words], capture_output=True, check=False).returncode, 0)


if __name__ == "__main__":
    unittest.main()
