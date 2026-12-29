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
CAN_SAVE = all(shutil.which(p) for p in ("qemu-system-x86_64", "as", "objcopy")) and os.access("/dev/kvm", os.W_OK)
# The smallest "Windows": says hello over the serial line again and again, and
# answers every line with "one program is open". Notes each start on port E9.
GUEST = r"""
.code16
start: mov $'B', %al
       out %al, $0xE9
       xor %ax, %ax
       mov %ax, %ds
greet: mov $0x7c00 + hello - start, %si
say:   lodsb
       test %al, %al
       jz listen
       mov %al, %ah
1:     mov $0x3FD, %dx
       in %dx, %al
       test $0x20, %al
       jz 1b
       mov %ah, %al
       mov $0x3F8, %dx
       out %al, %dx
       jmp say
listen: mov $0x40000, %ecx
wait:  dec %ecx
       jz greet
       mov $0x3FD, %dx
       in %dx, %al
       test $1, %al
       jz wait
       mov $0x3F8, %dx
       in %dx, %al
       cmp $10, %al
       jne listen
       mov $0x7c00 + reply - start, %si
       jmp say
hello: .asciz "hello\t1\n"
reply: .asciz "windows\t1\n"
       .org 510
       .word 0xAA55
"""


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
        self.program("kdialog", f'echo "$@" >>{self.root}/shown; [[ "$*" != *progressbar* ]] || echo org.kde.kdialog-7 /ProgressDialog')
        self.program("busctl", f'echo "$@" >>{self.root}/closed')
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
        self.assertIn("Opening letter.docx", (self.root / "shown").read_text())
        self.wait_for((self.root / "closed").exists, "the opening window stayed")
        self.assertIn("org.kde.kdialog-7 /ProgressDialog", (self.root / "closed").read_text())

        (self.root / "off").touch()
        self.assertEqual(service.wait(10), 0)
        self.assertIn("not running", self.tool("status").stdout)

    def real_pc(self):
        """A real virtual PC in place of Windows, saved and woken as the real one is."""
        (self.root / "guest.s").write_text(GUEST)
        subprocess.run(["as", "--32", "-o", self.root / "guest.o", self.root / "guest.s"], check=True)
        subprocess.run(["objcopy", "-O", "binary", "-j", ".text", self.root / "guest.o", self.root / "guest.img"], check=True)
        with (self.root / "guest.img").open("ab") as image:
            image.truncate(1 << 20)
        self.program("df", "echo Avail; echo 99999999")
        self.addCleanup(lambda: subprocess.run(["pkill", "-F", self.root / "pid"]))
        self.program("wistos-windows", f'''echo $$ >{self.root}/pid; saved=(); [[ ! -e {self.windows}/saved ]] || saved=(-S -incoming file:{self.windows}/saved)
exec timeout 60 qemu-system-x86_64 -machine q35 -enable-kvm -m 32 -display none -nic none \\
    -drive if=none,id=main,format=raw,file={self.root}/guest.img -device ide-hd,bus=ide.2,drive=main,bootindex=1 \\
    -chardev socket,id=helper,path={self.run_folder}/helper,server=on,wait=off -serial chardev:helper \\
    -chardev file,id=starts,path={self.root}/starts,append=on -device isa-debugcon,iobase=0xe9,chardev=starts \\
    -qmp unix:{self.run_folder}/qmp,server=on,wait=off "${{saved[@]}}"''')
        (self.windows / "apps").write_text("Word\tword\n")

    def starts(self):
        # The start-up software writes to this port too, so look for our letter alone.
        return (self.root / "starts").read_text(errors="replace").count("B") if (self.root / "starts").exists() else 0

    def status(self, wanted):
        self.wait_for(lambda: wanted in self.tool("status").stdout, f"never reported: {wanted}")

    @unittest.skipUnless(CAN_SAVE, "needs QEMU, KVM and an assembler")
    def test_windows_rests_and_continues_where_it_was(self):
        self.real_pc()
        (self.windows / "idle").write_text("1 3")
        service = self.start()
        self.status("0 open programs")
        starts = self.starts()
        self.status("paused")
        # Saved, and all its memory given back.
        self.assertEqual(service.wait(15), 0)
        self.assertTrue((self.windows / "saved").exists())
        self.assertFalse((self.windows / "saved.part").exists())

        self.start()
        key = "%016x" % self.fnv(b"word")
        self.assertEqual(self.tool("run", key).stderr, "")
        self.status("1 open programs")
        self.assertEqual(self.starts(), starts, "it started again and did not continue")
        self.assertFalse((self.windows / "saved").exists(), "an old state could be loaded onto a changed disk")

    @unittest.skipUnless(CAN_SAVE, "needs QEMU, KVM and an assembler")
    def test_a_damaged_saved_state_means_a_normal_start(self):
        self.real_pc()
        (self.windows / "saved").write_bytes(b"damaged" * 1000)
        self.start()
        self.status("0 open programs")
        self.assertFalse((self.windows / "saved").exists())

    @unittest.skipUnless(CAN_SAVE, "needs QEMU, KVM and an assembler")
    def test_signing_out_saves_windows(self):
        self.real_pc()
        service = self.start()
        self.status("0 open programs")
        self.assertEqual(self.tool("leave").stderr, "")
        self.assertEqual(service.wait(10), 0)
        self.assertTrue((self.windows / "saved").exists())

    @unittest.skipUnless(CAN_SAVE, "needs QEMU, KVM and an assembler")
    def test_open_programs_survive_signing_out(self):
        self.real_pc()
        (self.windows / "idle").write_text("1 2")
        service = self.start()
        self.assertEqual(self.tool("run", "%016x" % self.fnv(b"word")).stderr, "")
        self.status("1 open programs")
        starts = self.starts()
        self.assertEqual(self.tool("leave").stderr, "")
        self.assertEqual(service.wait(10), 0)
        self.assertTrue((self.windows / "open").exists())

        self.start()
        self.status("1 open programs")
        self.assertEqual(self.starts(), starts, "it started again and lost the open programs")
        self.assertFalse((self.windows / "open").exists())
        time.sleep(2)  # it must not pause while a program is open
        self.assertIn("1 open programs", self.tool("status").stdout)

    @unittest.skipUnless(CAN_SAVE, "needs QEMU, KVM and an assembler")
    def test_a_shutdown_is_never_paused_half_way(self):
        self.real_pc()
        (self.windows / "idle").write_text("1 2")
        self.start()
        self.status("0 open programs")
        self.assertEqual(self.tool("shutdown").stderr, "")
        time.sleep(3)
        self.assertNotIn("paused", self.tool("status").stdout)
        self.assertFalse((self.windows / "saved").exists())

    @staticmethod
    def fnv(data):
        value = 0xCBF29CE484222325
        for byte in data:
            value = (value ^ byte) * 0x100000001B3 % 2**64
        return value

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
