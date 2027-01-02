#!/usr/bin/env python3
"""The colours and window frames of our designs, for programs that are not ours."""
import importlib.util
import re
import unittest
import xml.etree.ElementTree as ET
from pathlib import Path

HERE = Path(__file__).resolve().parent.parent
SHARE = HERE / "files/usr/share"
spec = importlib.util.spec_from_file_location("draw_looks", HERE / "draw_looks.py")
looks = importlib.util.module_from_spec(spec)
spec.loader.exec_module(looks)


def light(colour):
    parts = [int(colour[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    parts = [one / 12.92 if one <= 0.04045 else ((one + 0.055) / 1.055) ** 2.4 for one in parts]
    return 0.2126 * parts[0] + 0.7152 * parts[1] + 0.0722 * parts[2]


class Looks(unittest.TestCase):
    def test_the_files_are_what_the_drawing_makes(self):
        for name, text in looks.everything():
            self.assertEqual((SHARE / name).read_text(), text, f"{name}: run draw_looks.py again")

    def test_every_piece_is_there(self):
        for name in looks.LOOKS:
            ids = {one.get("id") for one in ET.parse(SHARE / f"aurorae/themes/{name}/decoration.svg").iter()}
            for state in ("decoration", "decoration-inactive"):
                for piece in ("topleft", "top", "topright", "left", "center", "right", "bottomleft", "bottom", "bottomright"):
                    self.assertIn(f"{state}-{piece}", ids, name)

    def test_words_can_be_read(self):
        for name, look in looks.LOOKS.items():
            for front, back in (("text", "water"), ("text", "view"), ("text", "dip"), ("soft", "water"), ("on", "accent")):
                one, two = sorted((light(look[front]), light(look[back])), reverse=True)
                self.assertGreaterEqual((one + 0.05) / (two + 0.05), 4.5, f"{name}: {front} on {back}")

    def test_both_designs_use_them(self):
        for style in ("desktop", "horizon"):
            text = (SHARE / f"plasma/look-and-feel/org.wisos.{style}/contents/defaults").read_text()
            name = re.search(r"ColorScheme=(.*)", text)[1]
            self.assertIn(name, looks.LOOKS)
            # Our own frame waits for the freeze test (decision 57); this one takes our colours.
            self.assertIn("library=org.kde.breeze\ntheme=Breeze", text)


if __name__ == "__main__":
    unittest.main()
