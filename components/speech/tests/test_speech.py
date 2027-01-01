#!/usr/bin/env python3
"""Speech to text with a pretend microphone and a pretend engine; real.sh tries the real one."""
import json
import os
import stat
import subprocess
import tempfile
import unittest
from pathlib import Path

ENGINE = Path(__file__).resolve().parents[2] / "engine"
SIZE = 59_707_625


@unittest.skipUnless(subprocess.run(["sh", "-c", "command -v cargo"], capture_output=True).returncode == 0, "needs cargo")
class Speech(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.built = tempfile.TemporaryDirectory()
        subprocess.run([ENGINE / "build.sh", cls.built.name], check=True)
        cls.tool = Path(cls.built.name) / "usr/lib/wisos/shell-speech"

    @classmethod
    def tearDownClass(cls):
        cls.built.cleanup()

    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.home = Path(folder.name)
        self.bin = self.home / "bin"
        self.bin.mkdir()
        # Loud sound without an end, as a microphone gives it.
        self.program("pw-record", "exec tr '\\0' '@' </dev/zero")
        self.program("busctl", 'echo "b false"')
        self.program("engine", 'cat >"$HOME/sound.wav"; echo " Hello from the \\"test\\"."; echo " [BLANK_AUDIO]"')
        self.env = {"PATH": f"{self.bin}:/usr/bin:/bin", "HOME": str(self.home), "LC_ALL": "C.UTF-8", "WISOS_SPEECH": str(self.bin / "engine")}
        model = self.home / ".local/share/wisos/speech/base.bin"
        model.parent.mkdir(parents=True)
        with open(model, "wb") as file:
            file.truncate(SIZE)
        self.model = model

    def program(self, name, what):
        path = self.bin / name
        path.write_text(f"#!/bin/sh\n{what}\n")
        path.chmod(0o755)

    def start(self, *words):
        return subprocess.Popen([self.tool, *words], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, env=self.env)

    def test_from_the_voice_to_the_words(self):
        one = self.start("listen")
        first = one.stdout.readline()
        said, _ = one.communicate("stop\n", timeout=20)
        self.assertRegex(first, r"^level [1-9]\d*$")
        self.assertEqual(said.splitlines()[-2:], ["thinking", 'text "Hello from the \\"test\\"."'])
        sound = (self.home / "sound.wav").read_bytes()
        self.assertEqual((sound[:4], sound[8:12], len(sound) - 44), (b"RIFF", b"WAVE", int.from_bytes(sound[40:44], "little")))

    def test_it_never_goes_on_alone(self):
        # The desktop ended: nothing is understood, and the microphone is let go.
        one = self.start("listen")
        one.stdout.readline()
        said, _ = one.communicate("", timeout=20)
        self.assertEqual(one.returncode, 0)
        self.assertNotIn("thinking", said)
        self.assertFalse((self.home / "sound.wav").exists())

    def test_silence_is_not_given_to_the_engine(self):
        self.program("pw-record", "exec cat /dev/zero")
        one = self.start("listen")
        self.assertEqual(one.stdout.readline(), "level 0\n")
        said, _ = one.communicate("stop\n", timeout=20)
        self.assertEqual(said.splitlines()[-1], "nothing")
        self.assertFalse((self.home / "sound.wav").exists())

    def test_what_can_be_wrong(self):
        self.program("busctl", 'echo "b true"')
        self.assertEqual(self.start("listen").communicate("stop\n", timeout=20)[0], "trouble locked\n")
        self.program("busctl", "exit 1")
        self.program("pw-record", "exit 1")
        self.assertEqual(self.start("listen").communicate("stop\n", timeout=20)[0], "trouble microphone\n")
        self.program("engine", "cat >/dev/null; exit 1")
        sound = self.home / "a.wav"
        sound.write_bytes(b"RIFF" + b"@" * 32000)
        self.assertEqual(self.start("hear", str(sound)).communicate(timeout=20)[0], "thinking\ntrouble engine\n")
        os.truncate(self.model, 5)
        self.assertEqual(self.start("listen").communicate("stop\n", timeout=20)[0], "trouble file\n")
        self.assertEqual(json.loads(self.start("state").communicate(timeout=20)[0]), {"engine": True, "file": False})

    def test_a_wrong_file_is_thrown_away(self):
        self.model.unlink()
        self.program("curl", 'while [ "$1" != --output ]; do shift; done; echo evil >"$2"')
        self.assertEqual(self.start("fetch").communicate(timeout=20)[0].splitlines()[-1], "trouble file")
        self.assertEqual(list(self.model.parent.iterdir()), [])
        self.program("curl", "exit 23")
        self.assertEqual(self.start("fetch").communicate(timeout=20)[0].splitlines()[-1], "trouble disk")
        self.program("curl", "exit 6")
        self.assertEqual(self.start("fetch").communicate(timeout=20)[0].splitlines()[-1], "trouble network")

    def test_the_words_are_kept_and_nothing_is_written_over(self):
        paths = []
        for kind in ("notes", "notes", "text"):
            said = self.start("keep", kind).communicate("Milk; $(rm -rf x)\n\n", timeout=20)[0]
            self.assertTrue(said.startswith("kept "), said)
            paths.append(Path(json.loads(said[5:])))
        self.assertEqual(len(set(paths)), 3)
        self.assertEqual([one.suffix for one in paths], [".md", ".md", ".txt"])
        for one in paths:
            self.assertEqual(one.read_text(), "Milk; $(rm -rf x)\n")
            self.assertEqual(stat.S_IMODE(one.stat().st_mode), 0o600)


if __name__ == "__main__":
    unittest.main()
