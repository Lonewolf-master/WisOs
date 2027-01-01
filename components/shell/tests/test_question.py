#!/usr/bin/env python3
"""Questions in our look: reading KDE's words, and the way the answer comes back."""
import json
import os
import shutil
import subprocess
import tempfile
import time
import unittest
from pathlib import Path

FILES = Path(__file__).resolve().parent.parent / "files"
SCRIPT = FILES / "usr/local/bin/kdialog"
READER = """
const fs = require("fs"), made = { exports: {} };
new Function("module", fs.readFileSync(process.argv[1], "utf8").replace(".pragma library", ""))(made);
const A = made.exports, asked = A.read(process.argv.slice(2).map(one => one + "\\x1f").join(""));
console.log(JSON.stringify({ asked, first: A.first(asked), next: A.next(asked, 0, "b"), none: A.next(asked, 0, ""),
    fits: ["a.PNG", "b.jpg", "c.txt", "png"].filter(one => A.fits(asked.filter, A.endings("#x\\n50:image/png:*.png\\n50:image/jpeg:*.jpg\\n50:text/plain:*.txt"), one)),
    paths: A.paths(asked, ["/a", "/b c"]), said: A.said(asked, 1, asked.rows.map(one => one.on), "typed words") }));
"""


@unittest.skipUnless(shutil.which("node"), "needs node")
class Words(unittest.TestCase):
    def read(self, *words):
        done = subprocess.run(["node", "-e", READER, "--", FILES / "usr/share/wisos/shell/ask.js", *words], capture_output=True, text=True)
        self.assertEqual(done.returncode, 0, done.stderr)
        return json.loads(done.stdout)

    def test_a_menu(self):
        got = self.read("--title", "Size", "--icon", "x", "--default", "Big", "--menu", "How large?\\nChoose", "s", "Small", "b", "Big")
        self.assertEqual((got["asked"]["title"], got["asked"]["kind"], got["asked"]["text"]), ("Size", "menu", "How large?\nChoose"))
        self.assertEqual((got["first"], got["next"], got["none"], got["said"]), (1, 1, -1, "b\n"))

    def test_a_list_with_ticks(self):
        rows = ("a", "One", "on", "b", "Two", "off", "c", "Three", "on")
        self.assertEqual(self.read("--separate-output", "--checklist", "Which?", *rows)["said"], "a\nc\n")
        self.assertEqual(self.read("--checklist", "Which?", *rows)["said"], '"a" "c"\n')

    def test_files(self):
        got = self.read("--title=Open it", "--multiple", "--getopenfilename", "/home/me/", "image/jpeg *.png")
        self.assertEqual((got["asked"]["title"], got["asked"]["folder"], got["asked"]["several"], got["fits"], got["paths"]), ("Open it", "/home/me", True, ["a.PNG", "b.jpg"], "/a /b c\n"))
        self.assertEqual(self.read("--separate-output", "--multiple", "--getopenfilename", "/", "*.png *.jpg|Pictures\n*|All")["fits"], ["a.PNG", "b.jpg", "c.txt", "png"])
        self.assertEqual(self.read("--getopenfilename", "/", "image/*")["fits"], ["a.PNG", "b.jpg"])
        self.assertEqual(self.read("--getopenfilename", "/")["fits"], ["a.PNG", "b.jpg", "c.txt", "png"])
        got = self.read("--getsavefilename", "/home/me/My text.txt")["asked"]
        self.assertEqual((got["folder"], got["name"]), ("/home/me", "My text.txt"))
        got = self.read("--getsavefilename", "/x.txt")["asked"]
        self.assertEqual((got["folder"], got["name"]), ("/", "x.txt"))

    def test_lines_to_write(self):
        self.assertEqual(self.read("--inputbox", "Name?", "start")["asked"]["start"], "start")
        self.assertEqual(self.read("--password", "Secret?")["said"], "typed words\n")
        self.assertEqual(self.read("--msgbox", "--title is a word here")["asked"]["text"], "--title is a word here")


class Way(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.home = Path(folder.name)
        self.tool("theirs", 'echo "theirs $*"')

    def tool(self, name, text):
        (self.home / name).write_text("#!/bin/bash\n" + text + "\n")
        (self.home / name).chmod(0o755)

    def start(self, *words, **more):
        return subprocess.Popen([SCRIPT, *words], stdout=subprocess.PIPE, text=True, env={
            "PATH": f"{self.home}:{os.environ['PATH']}", "HOME": str(self.home), "XDG_RUNTIME_DIR": str(self.home), "WAYLAND_DISPLAY": "x",
            "WISOS_THEIR_KDIALOG": str(self.home / "theirs"), **more})

    def ask(self, *words, **more):
        one = self.start(*words, **more)
        said = one.communicate(timeout=20)[0]
        self.assertEqual(list(self.home.glob("wisos-ask.*")), [], "something stays behind")
        return one.returncode, said

    def test_the_answer_and_how_it_ended(self):
        self.tool("quickshell", r"""printf '0\n%s\n' 'my  secret\n' >"$WISOS_ANSWER" """)
        self.assertEqual(self.ask("--password", "Which?"), (0, "my  secret\\n\n"))
        self.tool("quickshell", 'echo 1 >"$WISOS_ANSWER"')
        self.assertEqual(self.ask("--yesno", "Sure?"), (1, ""))

    def test_what_ours_has_not_goes_to_theirs(self):
        self.tool("quickshell", 'echo 0 >"$WISOS_ANSWER"')
        self.assertEqual(self.ask("--getcolor"), (0, "theirs --getcolor\n"))
        self.assertEqual(self.ask("--yesno", "Sure?", WAYLAND_DISPLAY="")[1], "theirs --yesno Sure?\n")

    def test_files_have_a_window_of_their_own(self):
        self.tool("quickshell", r'''printf '0\n%s\n' "${2##*/}" >"$WISOS_ANSWER"''')
        for kind in ("--getopenfilename", "--getsavefilename", "--getexistingdirectory"):
            self.assertEqual(self.ask("--title", "x", kind, "/"), (0, "pick.qml\n"))
        self.assertEqual(self.ask("--msgbox", "x"), (0, "ask.qml\n"))

    def test_a_window_that_cannot_start(self):
        self.tool("quickshell", "exit 255")
        self.assertEqual(self.ask("--yesno", "Sure?"), (0, "theirs --yesno Sure?\n"))

    def test_the_window_goes_with_the_one_who_asked(self):
        self.tool("quickshell", 'echo $$ >"$XDG_RUNTIME_DIR/window"; exec sleep 60')
        for stop in ("terminate", "kill"):
            one = self.start("--yesno", "Sure?")
            self.addCleanup(one.stdout.close)
            note = self.home / "window"
            for _ in range(100):
                if note.exists() and note.read_text().strip():
                    break
                time.sleep(0.05)
            window = int(note.read_text())
            getattr(one, stop)()
            one.wait(timeout=10)
            for _ in range(100):
                if not Path(f"/proc/{window}").exists():
                    break
                time.sleep(0.05)
            self.assertFalse(Path(f"/proc/{window}").exists(), stop)
            note.unlink()


if __name__ == "__main__":
    unittest.main()
