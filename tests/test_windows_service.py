#!/usr/bin/env python3
"""The service for Windows programs, with a stand-in for Windows and FreeRDP."""
import os
import shutil
import socket
import subprocess
import tempfile
import time
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CRATE = ROOT / "components/windows-service"


@unittest.skipUnless(shutil.which("cargo"), "needs Rust")
class Service(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        subprocess.run(["cargo", "build", "-q", "--offline"], cwd=CRATE, check=True)

    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name)
        self.home = self.root / "home"
        self.windows = self.home / ".local/share/wistos/windows"
        self.entries = self.home / ".local/share/applications"
        self.run_folder = self.root / "run/wistos-windows"
        for place in (self.windows, self.home / "Documents", self.home / "Private", self.root / "bin", self.root / "run"):
            place.mkdir(parents=True)
        (self.windows / "setup.log").write_text("wistos-ready\n")
        (self.windows / "password").write_text("very-secret\n")
        # Windows runs until the file "off" appears.
        self.program("wistos-windows", f'while [[ -d {self.root}/bin && ! -e {self.root}/off ]]; do sleep 0.1; done')
        self.program("xfreerdp3", f'echo "$@" >{self.root}/arguments; cat >{self.root}/options; exec sleep 5')
        self.program("kdialog", f'echo "$@" >>{self.root}/shown')
        self.environment = {**os.environ, "HOME": str(self.home), "XDG_RUNTIME_DIR": str(self.root / "run"),
                            "PATH": f"{self.root}/bin:{os.environ['PATH']}"}
        self.environment.pop("XDG_DATA_HOME", None)

    def program(self, name, body):
        file = self.root / "bin" / name
        file.write_text(f"#!/bin/bash\n{body}\n")
        file.chmod(0o755)

    def tool(self, *words):
        return subprocess.run([CRATE / "target/debug/windows-service", *words], env=self.environment, capture_output=True, text=True, timeout=20)

    def wait_for(self, what, message):
        for _ in range(100):
            if result := what():
                return result
            time.sleep(0.05)
        self.fail(message)

    def start(self):
        service = subprocess.Popen([CRATE / "target/debug/windows-service", "serve"], env=self.environment,
                                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        self.addCleanup(service.wait)
        self.addCleanup(service.kill)
        self.wait_for((self.run_folder / "service").exists, "the service did not start")
        return service

    def helper(self):
        """Our stand-in for the helper inside Windows."""
        server = socket.socket(socket.AF_UNIX)
        self.addCleanup(server.close)
        server.bind(str(self.run_folder / "helper"))
        server.listen()
        server.settimeout(5)
        line = server.accept()[0]
        line.settimeout(5)
        self.addCleanup(line.close)
        return line, line.makefile("r")

    def test_programs_arrive_and_start(self):
        service = self.start()
        helper, heard = self.helper()
        # Asked for before Windows is ready: it waits, and the user is told.
        (self.home / "Documents/letter.docx").touch()
        self.assertEqual(self.tool("file", str(self.home / "Documents/letter.docx")).returncode, 0)
        helper.sendall(b"hello\t1\n")
        self.assertEqual(heard.readline(), "open\t\\\\tsclient\\Documents\\letter.docx\n")
        self.wait_for((self.root / "shown").exists, "nothing told the user to wait")

        helper.sendall("app\tWörd\tC:\\word.exe\napp\tbad\x07name\tx\napps-end\nwindows\t2\n".encode())
        entry = self.wait_for(lambda: [e for e in self.entries.glob("*.desktop") if "Wörd" in e.read_text()], "no Start entry")[0]
        self.assertEqual(len(list(self.entries.iterdir())), 2)  # the program, and opening files
        command = next(line for line in entry.read_text().splitlines() if line.startswith("Exec=")).split()
        self.assertEqual(command[:2], ["Exec=wistos-windows", "run"])
        self.assertEqual(self.tool("run", command[2]).returncode, 0)
        self.assertEqual(heard.readline(), "run\tC:\\word.exe\n")
        self.assertIn("2 open programs", self.tool("status").stdout)

        (self.root / "off").touch()
        self.assertEqual(service.wait(10), 0)
        self.assertIn("not running", self.tool("status").stdout)

    def test_private_files_and_unknown_programs_are_refused(self):
        self.start()
        (self.home / "Private/diary.txt").touch()
        (self.home / "Documents/link.txt").symlink_to(self.home / "Private/diary.txt")
        for file in ("Private/diary.txt", "Documents/link.txt"):
            refused = self.tool("file", str(self.home / file))
            self.assertEqual(refused.returncode, 1, file)
            self.assertIn("only open files in these folders: Documents", refused.stderr)
        self.assertIn("no longer in Windows", self.tool("run", "0123").stderr)

    def test_the_password_is_never_on_a_command_line(self):
        self.start()
        self.wait_for(lambda: (self.root / "options").exists() and (self.root / "options").read_text(), "no connection was made")
        self.assertIn("/p:very-secret", (self.root / "options").read_text())
        self.assertNotIn("secret", (self.root / "arguments").read_text())
        self.assertEqual(self.run_folder.stat().st_mode & 0o77, 0)

    def test_windows_that_is_not_installed_is_not_started(self):
        (self.windows / "setup.log").unlink()
        self.assertIn("not installed", self.tool("serve").stderr)


if __name__ == "__main__":
    unittest.main()
