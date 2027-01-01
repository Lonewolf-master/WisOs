#!/usr/bin/env python3
"""The networks this PC knows, with a pretend NetworkManager."""
import json
import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

ENGINE = Path(__file__).resolve().parents[2] / "engine"
ID = "11111111-2222-3333-4444-555555555555"
NMCLI = f"""#!/bin/sh
echo "$*" >>"$CALLS"
case "$*" in
  *ACTIVE,NAME*) printf '%s\\n' '{ID}:802-11-wireless:yes:yes:Caf\\:e' 'x:loopback:no:yes:lo' 'y:wireguard:no:no:Work' ;;
  *ipv4.method,IP4*) printf '%s\\n' ipv4.method:auto 'IP4.ADDRESS[1]:10.0.0.2/24' IP4.GATEWAY:10.0.0.1 ;;
  *--active*) echo {ID} ;;
  *import*) echo "Connection 'Work' ({ID}) successfully added." ;;
esac
"""


@unittest.skipUnless(shutil.which("cargo"), "needs Rust")
class Links(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        folder = tempfile.TemporaryDirectory()
        cls.addClassCleanup(folder.cleanup)
        cls.home = Path(folder.name)
        subprocess.run([ENGINE / "build.sh", folder.name], check=True)
        cls.tool = cls.home / "usr/lib/wisos/shell-links"
        for name, text in (("nmcli", NMCLI), ("kdialog", '#!/bin/sh\necho "$CHOSEN"\n')):
            (cls.home / name).write_text(text)
            (cls.home / name).chmod(0o755)

    def ran(self, *words, chosen=""):
        calls = self.home / "calls"
        calls.write_text("")
        done = subprocess.run([self.tool, *words], capture_output=True, text=True, check=False, env={"PATH": f"{self.home}:{os.environ['PATH']}", "HOME": str(self.home), "CALLS": str(calls), "CHOSEN": chosen})
        return done.returncode, done.stdout, calls.read_text().splitlines()

    def test_the_list(self):
        wifi, work = json.loads(self.ran("get")[1])
        self.assertEqual((wifi["name"], wifi["kind"], wifi["on"], wifi["fixed"], wifi["address"], wifi["dns"]), ("Caf:e", "wifi", True, False, "10.0.0.2/24", ""))
        self.assertEqual((work["kind"], work["auto"]), ("private", False))

    def test_an_own_address_counts_at_once(self):
        code, _, calls = self.ran("fixed", ID, "10.0.0.9/24", "10.0.0.1", "1.1.1.1")
        self.assertEqual((code, calls[0]), (0, f"connection modify uuid {ID} ipv4.addresses 10.0.0.9/24 ipv4.gateway 10.0.0.1 ipv4.dns 1.1.1.1 ipv4.method manual"))
        self.assertEqual(calls[-1], f"connection up uuid {ID}")

    def test_a_new_private_network_stays_off(self):
        code, _, calls = self.ran("import", chosen="/x/Work.conf")
        self.assertEqual((code, calls), (0, ["connection import type wireguard file /x/Work.conf", f"connection modify uuid {ID} connection.autoconnect no", f"connection down uuid {ID}"]))
        self.assertEqual(self.ran("import"), (0, "", []))  # nothing chosen

    def test_odd_words_change_nothing(self):
        for words in (("forget", "all"), ("fixed", ID, "10.0.0.9", "10.0.0.1", "1.1.1.1"), ("fixed", ID, "10.0.0.9/24", "router", "1.1.1.1"), ("auto", ID, "maybe"), ()):
            self.assertEqual(self.ran(*words), (2, "", []), words)


if __name__ == "__main__":
    unittest.main()
