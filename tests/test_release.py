import hashlib
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "image"))
import release


class Release(unittest.TestCase):
    def test_our_own_file_is_right(self):
        first = release.releases((ROOT / "RELEASES.md").read_text())[0]
        self.assertRegex(first["version"], r"^\d+\.\d+\.\d+$")

    def test_mistakes_are_refused(self):
        one = "## 0.2.0 A (May)\ntext\n"
        for text in ("", "## 0.2 A (May)\ntext\n", one + one, "## 0.1.0 B (May)\nx\n" + one, "## 0.3.0 B (May)\n\n" + one, one + "## Notes\nx\n"):
            with self.assertRaises(ValueError, msg=text):
                release.releases(text)
        self.assertEqual([x["version"] for x in release.releases("## 0.10.0 B (May)\nx\n## 0.9.0 A (May)\nx\n")], ["0.10.0", "0.9.0"])

    def publish(self, answer):
        """With a pretend Docker and a pretend Docker Hub. Nothing leaves the PC."""
        with tempfile.TemporaryDirectory() as folder:
            folder = Path(folder)
            for name, text in {"curl": f"printf {answer}", "docker": f'echo "$*" >>{folder}/said', "python3": "exit 1"}.items():
                (folder / name).write_text(f"#!/bin/sh\n{text}\n")
                (folder / name).chmod(0o755)
            (folder / "out").mkdir()
            (folder / "out/wisos-amd64.iso").write_bytes(b"image")
            (folder / "out/SHA256SUMS").write_text(hashlib.sha256(b"image").hexdigest() + "  wisos-amd64.iso\n")
            # release.py needs the real Python; only the page on Docker Hub is left out.
            (folder / "python3").write_text(f'#!/bin/sh\n[ "$1" = - ] && exit 1\nexec {sys.executable} "$@"\n')
            done = subprocess.run([ROOT / "image/docker/release.sh", folder / "out", "someone/wisos"], capture_output=True, text=True,
                                  env={**os.environ, "PATH": f"{folder}:{os.environ['PATH']}", "TOKEN": "none"})
            said = (folder / "said").read_text() if (folder / "said").exists() else ""
            return done, [line.split(":")[-1] for line in said.splitlines() if line.startswith("push")]

    def test_a_new_number_is_published(self):
        version = release.releases((ROOT / "RELEASES.md").read_text())[0]["version"]
        done, pushed = self.publish(404)
        self.assertEqual((done.returncode, pushed), (0, [version, version.rsplit(".", 1)[0], "latest"]), done.stderr)

    def test_a_published_number_is_never_replaced(self):
        done, pushed = self.publish(200)
        self.assertEqual((done.returncode, pushed), (0, ["dev"]), done.stderr)

    def test_without_an_answer_nothing_is_published(self):
        done, pushed = self.publish(503)
        self.assertEqual((done.returncode, pushed), (1, []))


if __name__ == "__main__":
    unittest.main()
