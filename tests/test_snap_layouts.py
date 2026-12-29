#!/usr/bin/env python3
"""Every snap layout must fill the screen exactly, on any screen size."""
import json
import shutil
import subprocess
import unittest
from pathlib import Path

SCRIPT = (Path(__file__).resolve().parent.parent
          / "os/config/includes.chroot/usr/share/kwin/scripts/org.wistos.snap/contents/ui/layouts.js")
SCREENS = [(0, 0, 1366, 724), (1920, 31, 2560, 1409), (50, 0, 1229, 767)]


@unittest.skipUnless(shutil.which("node"), "needs node")
class SnapLayouts(unittest.TestCase):
    def test_layouts_fill_the_screen_without_overlap(self):
        code = SCRIPT.read_text().replace(".pragma library", "") + """
            const screens = JSON.parse(process.argv[1]);
            console.log(JSON.stringify(screens.map(([x, y, width, height]) =>
                all.map(layout => layout.map(zone => place(zone, {x, y, width, height}))))));"""
        out = subprocess.run(["node", "-e", code, json.dumps(SCREENS)], capture_output=True, text=True, check=True)
        for (x, y, width, height), layouts in zip(SCREENS, json.loads(out.stdout)):
            for zones in layouts:
                self.assertEqual(sum(z["width"] * z["height"] for z in zones), width * height)
                for i, a in enumerate(zones):
                    self.assertTrue(x <= a["x"] and a["x"] + a["width"] <= x + width)
                    self.assertTrue(y <= a["y"] and a["y"] + a["height"] <= y + height)
                    for b in zones[i + 1:]:
                        self.assertTrue(a["x"] + a["width"] <= b["x"] or b["x"] + b["width"] <= a["x"]
                                        or a["y"] + a["height"] <= b["y"] or b["y"] + b["height"] <= a["y"])


if __name__ == "__main__":
    unittest.main()
