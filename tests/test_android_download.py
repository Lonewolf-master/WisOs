import hashlib
import json
import os
import re
import subprocess
import tempfile
import threading
import unittest
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

USR = Path(__file__).resolve().parent.parent / "os/config/includes.chroot/usr"
TOOL = USR / "lib/wistos/android-download"
DATA = os.urandom(900_000)


class Site(BaseHTTPRequestHandler):
    mode, requests = "good", []

    def do_GET(self):
        asked = self.headers.get("Range")
        Site.requests.append(asked)
        start = int(re.search(r"\d+", asked).group()) if asked and Site.mode != "no-resume" else 0
        body = DATA[start:]
        if Site.mode == "damaged":
            body = bytes(len(body))
        self.send_response(206 if start else 200)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        cut = Site.mode in ("drops", "no-resume") and len(Site.requests) < 3
        self.wfile.write(body[:300_000] if cut else body)

    def log_message(self, *args):
        pass


class Download(unittest.TestCase):
    def setUp(self):
        self.site = ThreadingHTTPServer(("127.0.0.1", 0), Site)
        threading.Thread(target=self.site.serve_forever, daemon=True).start()
        self.tmp = tempfile.TemporaryDirectory()
        self.folder = Path(self.tmp.name) / "files"
        self.list = Path(self.tmp.name) / "list.json"
        self.list.write_text(json.dumps([{
            "file": "system.img", "zip": "a.zip", "size": len(DATA),
            "url": f"http://127.0.0.1:{self.site.server_port}/a", "sha256": hashlib.sha256(DATA).hexdigest()}]))

    def tearDown(self):
        self.site.shutdown()
        self.site.server_close()
        self.tmp.cleanup()

    def get(self, mode):
        Site.mode, Site.requests = mode, []
        env = {k: v for k, v in os.environ.items() if k != "DBUS_SESSION_BUS_ADDRESS"}
        return subprocess.run([TOOL, self.folder, "--list", self.list, "--tries", "3", "--pause", "0"],
                              env=env, capture_output=True, text=True, timeout=30)

    def test_a_dropped_connection_continues_where_it_stopped(self):
        result = self.get("drops")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual((self.folder / "a.zip").read_bytes(), DATA)
        self.assertEqual(Site.requests, [None, "bytes=300000-", "bytes=600000-"])

    def test_a_finished_file_is_not_downloaded_again(self):
        self.assertEqual(self.get("good").returncode, 0)
        self.assertEqual(self.get("good").returncode, 0)
        self.assertEqual(Site.requests, [])

    def test_a_server_without_resume_still_works(self):
        self.assertEqual(self.get("no-resume").returncode, 0)
        self.assertEqual((self.folder / "a.zip").read_bytes(), DATA)

    def test_a_damaged_file_is_never_kept(self):
        self.assertEqual(self.get("damaged").returncode, 1)
        self.assertEqual(list(self.folder.iterdir()), [])

    def test_no_network_fails_and_keeps_the_part(self):
        self.folder.mkdir()
        (self.folder / "a.zip.part").write_bytes(DATA[:1000])
        self.site.shutdown()
        self.site.server_close()
        self.assertEqual(self.get("good").returncode, 1)
        self.assertEqual((self.folder / "a.zip.part").stat().st_size, 1000)

    def test_the_real_list_is_fixed_to_exact_files(self):
        items = json.loads((USR / "share/wistos/android-images.json").read_text())
        self.assertEqual([i["file"] for i in items], ["system.img", "vendor.img"])
        for item in items:
            self.assertRegex(item["sha256"], r"^[0-9a-f]{64}$")
            self.assertTrue(item["url"].startswith("https://sourceforge.net/projects/waydroid/files/images/"))
            self.assertIn(item["zip"], item["url"])


if __name__ == "__main__":
    unittest.main()
