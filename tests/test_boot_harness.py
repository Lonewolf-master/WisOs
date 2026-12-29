"""Prove the boot test can pass and fail, using tiny ISOs that only print text."""
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent / "boot"))
import boot_test

# x86 boot code: print the text that follows to the first serial port, then halt.
PRINTER = bytes.fromhex("31c0 8ed8 be157c ac 84c0 7406 baf803 ee ebf5 f4 ebfd")
# The same, but first overwrite sector 1 of the first hard disk (BIOS call 13h).
DISK_WRITER = bytes.fromhex("31c0 8ed8 8ec0 b80103 b90100 ba8000 bb007c cd13 be257c ac 84c0 7406 baf803 ee ebf5 f4 ebfd")
GOOD = "".join(f"WISTOS-CHECK {n} pass\r\n" for n in sorted(boot_test.REQUIRED)) + "WISTOS-RESULT pass\r\n"
TOOLS = shutil.which("qemu-system-x86_64") and shutil.which("xorriso")


class Verdict(unittest.TestCase):
    def test_good(self):
        self.assertEqual(boot_test.verdict(GOOD), [])

    def test_failed_check(self):
        log = GOOD.replace("desktop pass", "desktop fail").replace("RESULT pass", "RESULT fail")
        self.assertEqual(boot_test.verdict(log), ["check failed: desktop"])

    def test_missing_check_is_not_ignored(self):
        self.assertEqual(boot_test.verdict(GOOD.replace("WISTOS-CHECK firewall pass\r\n", "")),
                         ["check missing: firewall"])

    def test_only_known_requests_are_followed(self):
        log = "WISTOS-ASK picture snap-layouts\r\nWISTOS-ASK click 353 156\r\nWISTOS-ASK picture ../x\r\nWISTOS-ASK quit\r\n"
        self.assertEqual(boot_test.requests(log), ["picture snap-layouts", "click 353 156"])

    def test_silence_fails(self):
        self.assertTrue(boot_test.verdict("kernel panic"))


@unittest.skipUnless(TOOLS, "needs qemu-system-x86_64 and xorriso")
class RealBoot(unittest.TestCase):
    def boot(self, text, timeout=20, code=PRINTER):
        with tempfile.TemporaryDirectory() as tmp:
            tmp = Path(tmp)
            (tmp / "iso").mkdir()
            (tmp / "iso/boot.img").write_bytes((code + text.encode() + b"\0").ljust(2048, b"\0"))
            subprocess.run(["xorriso", "-as", "mkisofs", "-quiet", "-b", "boot.img", "-no-emul-boot",
                            "-boot-load-size", "4", "-o", str(tmp / "t.iso"), str(tmp / "iso")],
                           check=True, capture_output=True)
            found = boot_test.run(tmp / "t.iso", timeout=timeout, out=tmp / "out", memory=128, settle=0)
            return found, (tmp / "out/screen-bios.png").exists()

    def test_good_image_passes_and_leaves_a_screenshot(self):
        self.assertEqual(self.boot(GOOD), ([], True))

    def test_failing_image_is_caught(self):
        found, _ = self.boot(GOOD.replace("installer pass", "installer fail"))
        self.assertEqual(found, ["check failed: installer"])

    def test_writing_to_the_host_disk_is_caught(self):
        found, _ = self.boot(GOOD, code=DISK_WRITER)
        self.assertEqual(found, ["the image wrote to the host's internal disk"])

    def test_silent_image_times_out(self):
        found, _ = self.boot("hello\r\n", timeout=8)
        self.assertEqual(found, ["no result within 8 seconds"])


if __name__ == "__main__":
    unittest.main()
