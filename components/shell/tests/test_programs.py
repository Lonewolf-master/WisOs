#!/usr/bin/env python3
"""The functions behind Wis Calculator, Notes and Monitor."""
import importlib.util
import json
import os
import resource
import shutil
import signal
import subprocess
import tempfile
import time
import unittest
from pathlib import Path

TOOLS = Path(__file__).resolve().parent.parent / "files/usr/lib/wisos"


@unittest.skipUnless(shutil.which("qalc") and shutil.which("node"), "needs qalc and node")
class Sums(unittest.TestCase):
    def ask_all(self, texts):
        rules = TOOLS.parents[1] / "share/wisos/shell/sums.js"
        done = subprocess.run(["node", Path(__file__).parent / "sums_check.js", rules, json.dumps(texts)], capture_output=True, text=True, check=True)
        return list(zip(texts, json.loads(done.stdout)))

    def ask(self, text):
        return self.ask_all([text])[0][1]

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


@unittest.skipUnless(shutil.which("cargo"), "needs Rust")
class Notes(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        folder = tempfile.TemporaryDirectory()
        cls.addClassCleanup(folder.cleanup)
        subprocess.run([TOOLS.parents[4] / "engine/build.sh", folder.name], check=True)
        cls.tool = Path(folder.name) / "usr/lib/wisos/shell-notes"

    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.home = Path(folder.name)
        self.notes = self.home / "Notes"

    def run_tool(self, *words, text="", **more):
        return subprocess.run([self.tool, *words], input=text, capture_output=True, text=True, check=False,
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


@unittest.skipUnless(importlib.util.find_spec("PIL"), "needs Pillow")
class Pictures(unittest.TestCase):
    def setUp(self):
        from PIL import Image
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.home = Path(folder.name)
        picture = Image.new("RGB", (400, 200), "#204060")
        picture.paste("#ff0000", (0, 0, 100, 100))
        data = picture.getexif()
        data[0x0110] = "Camera"
        data[0x8825] = {1: "N", 2: (6.0, 27.0, 0.0)}
        picture.save(self.home / "p 2.jpg", exif=data, quality=95)
        picture.save(self.home / "p 10.png")
        (self.home / "text.txt").touch()
        self.Image = Image

    def run_tool(self, *words, **more):
        return subprocess.run([TOOLS / "shell-picture", *words], capture_output=True, text=True, check=False, **more)

    def test_list_and_about(self):
        self.assertEqual([one["name"] for one in json.loads(self.run_tool("list", self.home / "p 10.png").stdout)], ["p 2.jpg", "p 10.png"])
        found = json.loads(self.run_tool("about", self.home / "p 2.jpg").stdout)
        self.assertEqual((found["wide"], found["high"], found["camera"], found["place"]), (400, 200, "Camera", True))
        self.assertEqual(json.loads(self.run_tool("about", self.home / "text.txt").stdout)["wide"], 0)

    def test_a_change_is_a_copy_without_the_place(self):
        old = self.home / "p 2.jpg"
        before = old.read_bytes()
        with self.Image.open(old) as picture:
            self.assertTrue(picture.getexif().get_ifd(0x8825), "the test needs a photo that says where it was taken")
        new = Path(json.loads(self.run_tool("copy", old, "turn=90", "crop=0,0,0.5,1", "light=1.2").stdout)["path"])
        self.assertEqual(old.read_bytes(), before)
        with self.Image.open(new) as picture:
            self.assertEqual(picture.size, (100, 400))
            self.assertEqual(picture.getexif().get(0x0110), "Camera")
            self.assertFalse(picture.getexif().get_ifd(0x8825))
        again = json.loads(self.run_tool("copy", old, "mirror=yes").stdout)["path"]
        self.assertTrue(again.endswith("p 2 (changed 2).jpg"))
        with self.Image.open(again) as picture:
            self.assertGreater(picture.getpixel((390, 10))[0], 200)

    def test_wrong_orders_and_no_room(self):
        old = self.home / "p 10.png"
        for words in ((), ("turn=45",), ("crop=0.5,0,0.9,1",), ("light=9",), ("x=1",)):
            self.assertEqual(self.run_tool("copy", old, *words).returncode, 2, words)

        def little():
            signal.signal(signal.SIGXFSZ, signal.SIG_IGN)
            resource.setrlimit(resource.RLIMIT_FSIZE, (50, 50))
        self.assertEqual(self.run_tool("copy", old, "turn=90", preexec_fn=little).returncode, 4)
        self.assertEqual(len(list(self.home.iterdir())), 3)


@unittest.skipUnless(shutil.which("cargo"), "needs Rust")
class Media(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        folder = tempfile.TemporaryDirectory()
        cls.addClassCleanup(folder.cleanup)
        subprocess.run([TOOLS.parents[4] / "engine/build.sh", folder.name], check=True)
        cls.tool = Path(folder.name) / "usr/lib/wisos/shell-media"
        cls.home = Path(folder.name) / "my music"
        (cls.home / "B").mkdir(parents=True)
        for name in ("B/10 end.mp3", "B/2 é#.OGG", "B/film.mkv", "B/cover.jpg", "B/.hidden.mp3", "text.txt", "odd"):
            (cls.home / name).touch()
        (cls.home / "B/round").symlink_to(cls.home)

    def ask(self, *words):
        return json.loads(subprocess.run([self.tool, *words], capture_output=True, text=True, check=True).stdout)

    def test_list(self):
        found = self.ask("list", self.home, "/nowhere")
        self.assertEqual([(one["name"], one["film"]) for one in found], [("2 é#", False), ("10 end", False), ("film", True)])
        self.assertTrue(found[0]["cover"].endswith("/my%20music/B/cover.jpg"))
        self.assertEqual(self.ask("list", self.home.as_uri()), found)

    def test_beside(self):
        found = self.ask("beside", (self.home / "B/10 end.mp3").as_uri())
        self.assertEqual(found["all"][found["at"]]["name"], "10 end")
        found = self.ask("beside", self.home / "odd")
        self.assertEqual(found["all"][found["at"]]["name"], "odd")
        self.assertEqual(subprocess.run([self.tool, "beside", self.home / "gone"], check=False).returncode, 1)


@unittest.skipUnless(shutil.which("cargo"), "needs Rust")
class Texts(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        folder = tempfile.TemporaryDirectory()
        cls.addClassCleanup(folder.cleanup)
        subprocess.run([TOOLS.parents[4] / "engine/build.sh", folder.name], check=True)
        cls.tool = Path(folder.name) / "usr/lib/wisos/shell-text"

    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.home = Path(folder.name)
        self.file = self.home / "a b.txt"

    def run_tool(self, *words, text="", **more):
        return subprocess.run([self.tool, *words], input=text.encode(), capture_output=True, check=False, env={**os.environ, "XDG_STATE_HOME": str(self.home / "state")}, **more)

    def ask(self, *words, text=""):
        done = self.run_tool(*words, text=text)
        self.assertEqual(done.returncode, 0, done.stderr)
        return json.loads(done.stdout)

    def test_nothing_changes_that_nobody_changed(self):
        for what in ("x\u00a0y\r\n\r\nz".encode(), b"caf\xe9\n", "\ufeffmark\n".encode(), "wide \U0001f600\n".encode("utf-16"), b"mixed\r\nends\n", b"", b"no end"):
            self.file.write_bytes(what)
            one = self.ask("read", self.file)
            self.ask("write", self.file, one["stamp"], one["coding"], one["ends"], text=one["text"])
            self.assertEqual(self.file.read_bytes(), what)

    def test_rights_labels_and_links_stay(self):
        self.file.write_text("old")
        self.file.chmod(0o750)
        try:
            os.setxattr(self.file, "user.xdg.tags", b"Red")
            labels = True
        except OSError:
            labels = False
        link = self.home / "link"
        link.symlink_to(self.file)
        other = self.home / "other name"
        for again in range(2):
            self.ask("write", link, self.ask("read", link)["stamp"], "utf-8", "lf", text=f"new {again}")
            self.assertTrue(link.is_symlink())
            self.assertEqual((self.file.read_text(), self.file.stat().st_mode & 0o777), (f"new {again}", 0o750))
            if labels:
                self.assertEqual(os.getxattr(self.file, "user.xdg.tags"), b"Red")
            if not again:
                # A file with two names is changed under both.
                os.link(self.file, other)
        self.assertEqual(other.read_text(), "new 1")

    def test_what_somebody_else_wrote_is_not_lost(self):
        self.file.write_text("one")
        seen = self.ask("read", self.file)["stamp"]
        self.file.write_text("theirs")
        self.assertEqual(self.run_tool("write", self.file, seen, "utf-8", "lf", text="mine").returncode, 3)
        self.assertEqual(self.file.read_text(), "theirs")
        self.ask("write", self.file, "any", "utf-8", "lf", text="mine")
        self.assertEqual(self.file.read_text(), "mine")

    def test_a_full_disk_leaves_the_old_text(self):
        def little():
            signal.signal(signal.SIGXFSZ, signal.SIG_IGN)
            resource.setrlimit(resource.RLIMIT_FSIZE, (50, 50))
        self.file.write_text("old")
        for names in (1, 2):
            self.assertEqual(self.run_tool("write", self.file, "any", "utf-8", "lf", text="x" * 500, preexec_fn=little).returncode, 4)
            self.assertEqual(self.file.read_text(), "old")
            if names == 1:
                os.link(self.file, self.home / "second")
        self.assertEqual({one.name for one in self.home.iterdir()}, {"a b.txt", "second"})

    def test_what_is_no_text_and_what_is_not_mine(self):
        self.file.write_bytes(b"\x7fELF\0\0")
        self.assertEqual(self.run_tool("read", self.file).returncode, 5)
        self.assertEqual(self.run_tool("read", "/dev/zero").returncode, 5)
        self.assertEqual(self.run_tool("read", self.home / "gone").returncode, 4)
        self.assertEqual(self.run_tool("keep", "../x", "", "0", "utf-8", "lf").returncode, 2)
        if os.getuid():
            self.file.write_text("locked")
            self.file.chmod(0o444)
            self.assertTrue(self.ask("read", self.file)["locked"])
            self.assertEqual(self.run_tool("write", self.file, "any", "utf-8", "lf", text="x").returncode, 4)
            self.assertEqual(self.file.read_text(), "locked")

    def test_what_is_not_saved_comes_back(self):
        self.ask("keep", "k1", "/some/file", "7", "utf-8", "crlf", text='first\nline "2"')
        self.assertEqual(self.ask("kept"), [{"id": "k1", "path": "/some/file", "stamp": "7", "coding": "utf-8", "ends": "crlf", "text": 'first\nline "2"'}])
        self.assertEqual((self.home / "state/wisos-text/k1").stat().st_mode & 0o777, 0o600)
        self.ask("drop", "k1")
        self.ask("drop", "k1")
        self.assertEqual(self.ask("kept"), [])


@unittest.skipUnless(shutil.which("cargo"), "needs Rust")
class DatesAndNews(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        folder = tempfile.TemporaryDirectory()
        cls.addClassCleanup(folder.cleanup)
        subprocess.run([TOOLS.parents[4] / "engine/build.sh", folder.name], check=True)
        cls.tools = Path(folder.name) / "usr/lib/wisos"

    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.home = Path(folder.name)
        self.calls = self.home / "calls"
        curl = 'while [ $# -gt 0 ]; do case "$1" in --output) out=$2 ;; --etag-save) tag=$2 ;; esac; shift; done; [ -n "$FEED" ] || exit 6; echo t >"$tag"; printf %s "$FEED" >"$out"'
        for name, text in {"systemctl": "", "notify-send": "", "pw-play": "", "curl": curl}.items():
            (self.home / name).write_text(f'#!/bin/bash\necho "{name} $*" >>"$CALLS"\n{text}\n')
            (self.home / name).chmod(0o755)

    def ask(self, tool, *words, feed="", code=0):
        self.calls.write_text("")
        done = subprocess.run([self.tools / f"shell-{tool}", *words], capture_output=True, text=True, check=False, env={
            "PATH": f"{self.home}:{os.environ['PATH']}", "HOME": str(self.home), "CALLS": str(self.calls), "FEED": feed})
        self.assertEqual(done.returncode, code, done.stderr)
        return json.loads(done.stdout) if done.stdout else None

    def test_an_appointment_from_first_to_last(self):
        one = self.ask("dates", "add", "2099-01-31", "09:30", "monthly", "60", 'Rent; "$(id)", now')
        unit = self.home / ".config/systemd/user/wisos-dates.timer"
        self.assertIn("OnCalendar=2099-01-31 08:30:00", unit.read_text())
        self.assertNotIn("Rent", unit.read_text())
        self.assertEqual([day["day"] for day in self.ask("dates", "list", "2099-01-01", "2099-04-30")], ["2099-01-31", "2099-03-31"])
        self.ask("dates", "change", one, "2099-02-01", "-", "never", "-", "Moved")
        self.assertEqual([(day["day"], day["time"], day["name"]) for day in self.ask("dates", "list", "2099-01-01", "2099-04-30")], [("2099-02-01", "-", "Moved")])
        self.assertFalse(unit.exists())
        self.ask("dates", "remove", one)
        self.assertEqual(self.ask("dates", "list", "2099-01-01", "2099-04-30"), [])
        self.ask("dates", "remove", "../../x", code=2)

    def test_what_was_due_while_the_pc_was_off_is_told_once(self):
        self.ask("dates", "add", "2020-05-01", "10:00", "never", "0", "--help")
        (self.home / ".local/share/wisos/calendar/told").write_text("1000")
        self.ask("dates", "ring")
        self.assertIn("-- --help 2020-05-01, 10:00", self.calls.read_text())
        self.ask("dates", "ring")
        self.assertNotIn("notify-send", self.calls.read_text())

    def test_news_stay_without_a_network(self):
        feed = "<rss><item><title>One</title><link>https://a.example/1</link></item></rss>"
        self.assertEqual(self.ask("news", "get", "World"), [])
        self.assertEqual([one["title"] for one in self.ask("news", "get", "World", feed=feed)], ["One"])
        kept = self.home / ".cache/wisos/news/globalvoices.xml"
        self.ask("news", "get", "World", feed="<x/>")
        self.assertEqual(self.calls.read_text(), "", "asked again too soon")
        os.utime(kept, (1, 1))
        self.assertEqual([one["title"] for one in self.ask("news", "get", "World")], ["One"])
        self.assertIn("curl", self.calls.read_text())

    def test_own_feeds(self):
        self.ask("news", "own", "https://a.example/feed")
        self.ask("news", "own", "file:///etc/passwd", code=2)
        self.ask("news", "get", "My feeds")
        self.assertIn("--url https://a.example/feed", self.calls.read_text())
        self.ask("news", "get", "Nothing", code=2)


@unittest.skipUnless(shutil.which("cargo"), "needs Rust")
class Alarms(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        folder = tempfile.TemporaryDirectory()
        cls.addClassCleanup(folder.cleanup)
        subprocess.run([TOOLS.parents[4] / "engine/build.sh", folder.name], check=True)
        cls.tool = Path(folder.name) / "usr/lib/wisos/shell-alarm"

    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.home = Path(folder.name)
        for name, text in {"systemctl": "", "systemd-run": "", "pw-play": "sleep 0.1", "notify-send": "sleep 0.2; echo ${ANSWER:-stop}"}.items():
            (self.home / name).write_text(f'#!/bin/bash\necho "{name} $*" >>"$CALLS"\n{text}\n')
            (self.home / name).chmod(0o755)

    def run_tool(self, *words, answer="stop"):
        calls = self.home / "calls"
        calls.write_text("")
        done = subprocess.run([self.tool, *words], capture_output=True, text=True, check=False, env={
            "PATH": f"{self.home}:{os.environ['PATH']}", "HOME": str(self.home), "XDG_CONFIG_HOME": str(self.home), "CALLS": str(calls), "ANSWER": answer, "WISOS_RING": "5"})
        return done, calls.read_text()

    def all(self):
        return json.loads(self.run_tool("list")[0].stdout)

    def test_an_alarm_on_days_rings_and_stays(self):
        self.assertEqual(self.run_tool("add", "07:30", "Fri,Mon", "Work; $(id)")[0].returncode, 0)
        alarm = self.all()["alarms"][0]
        unit = self.home / f"systemd/user/wisos-alarm-{alarm['id']}.timer"
        self.assertIn("OnCalendar=Mon,Fri *-*-* 07:30:00", unit.read_text())
        self.assertIn("Work; $(id)", self.run_tool("ring", alarm["id"])[1])
        self.assertTrue(self.all()["alarms"][0]["on"])
        self.run_tool("off", alarm["id"])
        self.assertFalse(unit.exists())
        self.run_tool("remove", alarm["id"])
        self.assertEqual(self.all()["alarms"], [])

    def test_once_is_off_afterwards(self):
        self.run_tool("add", "00:00", "once")
        alarm = self.all()["alarms"][0]
        self.assertRegex((self.home / f"systemd/user/wisos-alarm-{alarm['id']}.timer").read_text(), r"OnCalendar=\d{4}-\d\d-\d\d 00:00:00")
        self.run_tool("ring", alarm["id"])
        self.assertFalse(self.all()["alarms"][0]["on"])

    def test_a_timer_and_five_minutes_more(self):
        self.assertIn("--on-active=90", self.run_tool("timer", "90", "tea")[1])
        timer = self.all()["timers"][0]
        self.assertIn("--on-active=300", self.run_tool("ring", timer["id"], answer="later")[1])
        self.assertEqual([one["name"] for one in self.all()["timers"]], ["tea"])
        self.run_tool("stop", self.all()["timers"][0]["id"])
        self.assertEqual(self.all()["timers"], [])

    def test_a_timer_that_came_due_while_the_pc_slept_still_rings(self):
        self.run_tool("timer", "60", "tea")
        file = self.home / "wisos-alarms.json"
        late = json.loads(file.read_text())
        late["timers"][0]["end"] -= 3600
        file.write_text(json.dumps(late))
        self.assertEqual(self.all()["timers"], [])
        # Something else is saved before it rings.
        self.run_tool("add", "07:30", "once")
        done, calls = self.run_tool("ring", late["timers"][0]["id"])
        self.assertEqual(done.returncode, 0)
        self.assertIn("tea Timer", calls)
        self.assertIn("pw-play", calls)

    def test_zones_and_odd_words(self):
        zones = json.loads(self.run_tool("zones", "Asia/Tokyo", "Nowhere/X", "../etc/passwd")[0].stdout)
        self.assertEqual(zones, {"Asia/Tokyo": 540})
        self.assertIn("Africa/Lagos", json.loads(self.run_tool("zones")[0].stdout))
        for words in (("add", "24:00", "once"), ("add", "7:30", "once"), ("add", "07:30", "Foo"), ("timer", "0"), ("timer", "x"), ("stop", "a;b"), ()):
            self.assertEqual(self.run_tool(*words)[0].returncode, 2, words)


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
