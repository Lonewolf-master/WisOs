#!/usr/bin/env python3
"""The Windows virtual PC: what it refuses, what it protects and how it starts."""
import json
import os
import shutil
import socket
import subprocess
import tempfile
import time
import unittest
from pathlib import Path
from xml.etree import ElementTree

SCRIPT = Path(__file__).resolve().parent.parent / "os/config/includes.chroot/usr/bin/wistos-windows"
ANSWERS = SCRIPT.parent.parent / "lib/wistos/windows-answers"
CAN_RUN = (all(shutil.which(p) for p in ("qemu-system-x86_64", "qemu-img")) and os.access("/dev/kvm", os.W_OK)
           and Path("/usr/share/OVMF/OVMF_CODE_4M.ms.fd").exists())


@unittest.skipUnless(shutil.which("xorriso") and shutil.which("7z"), "needs xorriso and 7z")
class Windows(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name)
        self.bin = self.root / "bin"
        self.data = self.root / "data"
        self.disk = self.data / "wistos/windows/disk.qcow2"
        self.bin.mkdir()
        self.program("wistos-hwcheck", "echo 'needs 14.5 GiB RAM, found 7.5'; exit ${BLOCKED:-0}")
        self.program("swtpm", "exit 0")
        self.program("xfreerdp3", "exit 0")
        self.program("systemctl", "exit ${FIREWALL_OFF:-0}")
        # Stand-in for the real group: "sg" notes it, and "id" reads the note.
        self.program("sg", 'IN_GROUP=$1 exec bash -c "$3"')
        self.program("id", 'if [[ "$*" == -gn ]]; then echo "${IN_GROUP:-users}"; else exec /usr/bin/id "$@"; fi')
        self.program("df", "echo Avail; echo ${FREE_KB:-200000000}")
        self.iso = self.root / "win, 11.iso"
        self.make_iso("[Available UI Languages]\nde-DE = 3\nen-US = 3\n\n[Fallback Languages]\nen-US = en-us\n")

    def make_iso(self, languages):
        tree = self.root / "tree"
        (tree / "sources").mkdir(parents=True, exist_ok=True)
        (tree / "sources/lang.ini").write_text(languages)
        self.iso.unlink(missing_ok=True)
        subprocess.run(["xorriso", "-as", "mkisofs", "-quiet", "-J", "-R", "-o", self.iso, tree], check=True,
                       capture_output=True)

    def program(self, name, body):
        (self.bin / name).write_text(f"#!/bin/bash\n{body}\n")
        (self.bin / name).chmod(0o755)

    def environment(self, **more):
        return {**os.environ, "PATH": f"{self.bin}:{os.environ['PATH']}", "XDG_DATA_HOME": str(self.data),
                "XDG_RUNTIME_DIR": str(self.root), "WISTOS_DISPLAY": "none",
                "WISTOS_ANSWERS": str(ANSWERS), "LANG": "en_NG.UTF-8", "LC_ALL": "", **more}

    def ask(self, *words, **more):
        return subprocess.run([SCRIPT, *words], env=self.environment(**more), capture_output=True, text=True,
                              stdin=subprocess.DEVNULL, timeout=30)

    def with_disk(self):
        self.disk.parent.mkdir(parents=True)
        self.disk.write_text("precious")

    def through_terminal(self, *words, answer):
        """Runs it in a terminal, where questions are asked as text."""
        return subprocess.run(["script", "-qec", " ".join([str(SCRIPT), *words]), "/dev/null"], input=answer + "\n",
                              env=self.environment(), capture_output=True, text=True, timeout=30)

    def test_a_blocked_pc_is_refused_with_the_reason(self):
        out = self.through_terminal_blocked()
        self.assertIn("needs 14.5 GiB RAM", out)
        self.assertFalse(self.disk.exists())

    def through_terminal_blocked(self):
        self.program("wistos-hwcheck", "echo 'needs 14.5 GiB RAM, found 7.5'; exit 2")
        return self.through_terminal("setup", f"'{self.iso}'", answer="").stdout

    def test_an_existing_windows_is_never_overwritten(self):
        self.with_disk()
        self.assertIn("already set up", self.through_terminal("setup", f"'{self.iso}'", answer="").stdout)
        self.assertEqual(self.disk.read_text(), "precious")

    def test_remove_needs_a_clear_yes(self):
        self.with_disk()
        self.through_terminal("remove", answer="")
        self.assertTrue(self.disk.exists())
        self.through_terminal("remove", answer="y")
        self.assertFalse(self.disk.exists())

    def test_windows_never_starts_without_its_firewall_or_group(self):
        self.with_disk()
        self.program("qemu-system-x86_64", f"touch {self.root}/started")
        self.program("systemctl", "exit 3")
        self.assertIn("firewall for Windows is off", self.through_terminal("install", answer="").stdout)
        self.program("systemctl", "exit 0")
        self.program("sg", 'exec bash -c "$3"')  # the group is refused
        self.assertIn("could not be separated", self.through_terminal("install", answer="").stdout)
        self.assertFalse((self.root / "started").exists())

    def hidden(self):
        """How many megabytes and processors the hidden Windows gets."""
        self.program("qemu-system-x86_64", f'echo "$@" >{self.root}/arguments')
        done = self.ask("hidden", WISTOS_WINDOWS_PORT="1")
        self.assertEqual(done.returncode, 0, done.stderr)
        words = (self.root / "arguments").read_text().split()
        return words[words.index("-m") + 1], words[words.index("-smp") + 1], "-incoming" in words

    def test_a_saved_windows_keeps_its_size(self):
        self.with_disk()
        home = self.disk.parent
        (home / "setup.log").write_text("wistos-ready\n")
        (home / "memory").write_text("1500\n")
        (home / "processors").write_text("1\n")
        self.assertEqual(self.hidden(), ("1500", "1", False))
        (home / "saved").touch()
        (home / "memory").write_text("1600\n")
        self.assertEqual(self.hidden(), ("1500", "1", True))
        (home / "saved").unlink()
        self.assertEqual(self.hidden(), ("1600", "1", False))
        # A number this PC cannot give, or nonsense, means the normal size.
        for wrong in ("99999999", "0", "a[$(touch hacked)]"):
            (home / "memory").write_text(wrong)
            self.assertGreater(int(self.hidden()[0]), 1600)

    def test_settings_are_kept(self):
        self.with_disk()
        (self.root / "home/Music").mkdir(parents=True)
        self.program("kdialog", f'''echo "$@" >>{self.root}/shown
n=$(cat {self.root}/n 2>/dev/null || echo 0); echo $((n + 1)) >{self.root}/n
answers=(idle never folders Music memory 4096 memory auto); [[ -n "${{answers[n]:-}}" ]] && echo "${{answers[n]}}"''')
        self.assertEqual(self.ask("settings", HOME=str(self.root / "home")).returncode, 0)
        home = self.disk.parent
        self.assertEqual((home / "idle").read_text(), "never\n")
        self.assertEqual((home / "folders").read_text(), "Music\n")
        self.assertFalse((home / "memory").exists())
        self.assertIn("Music Music off", (self.root / "shown").read_text())

    def test_wrong_file_and_full_disk_are_refused(self):
        self.iso.write_text("not a disc")
        self.assertIn("not an installer disc", self.through_terminal("setup", f"'{self.iso}'", answer="").stdout)
        self.program("df", "echo Avail; echo 1048576")
        self.assertIn("1 GB is free", self.through_terminal("setup", f"'{self.iso}'", answer="").stdout)
        self.assertFalse(self.disk.exists())

    def make_answers(self, **more):
        disc = self.root / "answers.iso"
        done = subprocess.run([ANSWERS, self.iso, disc, self.root / "password"], env=self.environment(**more),
                              capture_output=True, text=True)
        if done.returncode:
            return done.stderr
        return subprocess.run(["7z", "e", "-so", disc, "autounattend.xml"], capture_output=True, text=True).stdout

    def test_answers_use_a_language_the_disc_has(self):
        name = "{urn:schemas-microsoft-com:unattend}"
        for lang, setup, own in (("en_NG.UTF-8", "en-US", "en-NG"), ("de_AT.UTF-8", "de-DE", "de-AT"),
                                 ("fr_FR.UTF-8", "de-DE", "fr-FR"), ("C.UTF-8", "en-US", "en-US")):
            page = ElementTree.fromstring(self.make_answers(LANG=lang))
            self.assertEqual({e.text for e in page.iter(name + "UILanguage")}, {setup}, lang)
            self.assertEqual({e.text for e in page.iter(name + "UserLocale")}, {own}, lang)
        password = (self.root / "password").read_text().strip()
        self.assertGreater(len(password), 20)
        self.assertEqual([e.text for e in page.iter(name + "Value")], [password] * 2)

    def test_a_disc_without_windows_and_a_refused_licence_change_nothing(self):
        self.program("swtpm", "exit 0")
        refused = self.through_terminal("setup", f"'{self.iso}'", answer="n")
        self.assertIn("licence terms", refused.stdout)
        self.make_iso("nothing here")
        self.assertIn("not a Windows installer", self.make_answers())
        self.assertFalse(self.disk.exists())

    @unittest.skipUnless(CAN_RUN, "needs QEMU, KVM and Secure Boot firmware")
    def test_the_virtual_pc_really_starts(self):
        # Everything except the security chip, which needs the real swtpm.
        self.program("qemu-system-x86_64", 'args=(); while (($#)); do case "$1" in -tpmdev) shift 2 ;; '
                     '-chardev) [[ "$2" == *id=tpm* ]] || args+=("$1" "$2"); shift 2 ;; '
                     '-device) [[ "$2" == tpm* ]] || args+=("$1" "$2"); shift 2 ;; -m) args+=(-m 512); shift 2 ;; '
                     f'*) args+=("$1"); shift ;; esac; done; exec {shutil.which("qemu-system-x86_64")} "${{args[@]}}"')
        done = self.through_terminal("setup", f"'{self.iso}'", answer="y")
        self.assertIn("Ready", done.stdout)
        self.assertEqual((self.disk.parent / "answers.iso").stat().st_mode & 0o77, 0)  # it holds the password
        errors = self.root / "errors"
        with errors.open("w") as log:
            pc = subprocess.Popen([SCRIPT, "install"], env=self.environment(), stderr=log, stdin=subprocess.DEVNULL)
        self.addCleanup(pc.wait)
        self.addCleanup(pc.kill)
        for _ in range(50):
            time.sleep(0.2)
            if pc.poll() is not None or (self.root / "wistos-windows/qmp").exists():
                break
        self.assertIsNone(pc.poll(), errors.read_text())
        with socket.socket(socket.AF_UNIX) as s:
            s.connect(str(self.root / "wistos-windows/qmp"))
            lines = s.makefile("rw")
            lines.readline()
            for command in ("qmp_capabilities", "query-status"):
                lines.write(json.dumps({"execute": command}) + "\n")
                lines.flush()
                answer = json.loads(lines.readline())
        self.assertEqual(answer["return"]["status"], "running")
        lines.close()
        self.assertIn("already running", self.through_terminal("install", answer="").stdout)
        self.assertIn("Shut Windows down first", self.through_terminal("remove", answer="y").stdout)
        self.assertTrue(self.disk.exists())
        self.assertEqual(self.ask("stop").returncode, 0)  # still reachable after the second start


if __name__ == "__main__":
    unittest.main()
