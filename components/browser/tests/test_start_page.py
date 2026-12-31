#!/usr/bin/env python3
"""The start page can be read by people who see less well (WCAG 2.2, level AA)."""
import re
import unittest
from pathlib import Path

PAGE = (Path(__file__).resolve().parent.parent / "wistoria/newtab.html").read_text()


def light(colour):
    digits = colour.lstrip("#")
    digits = "".join(2 * one for one in digits) if len(digits) == 3 else digits
    parts = [int(digits[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    red, green, blue = (one / 12.92 if one <= 0.04045 else ((one + 0.055) / 1.055) ** 2.4 for one in parts)
    return 0.2126 * red + 0.7152 * green + 0.0722 * blue


def contrast(one, other):
    dark, bright = sorted((light(one), light(other)))
    return (bright + 0.05) / (dark + 0.05)


class StartPage(unittest.TestCase):
    def test_the_measure_is_right(self):
        self.assertAlmostEqual(contrast("#000", "#ffffff"), 21)

    def test_text_stands_out_in_light_and_dark(self):
        looks = [dict(re.findall(r"--(\w+): (#\w+)", block)) for block in re.findall(r":root \{([^}]*--back[^}]*)\}", PAGE)]
        self.assertEqual(len(looks), 2)
        for look in looks:
            for text, back, least in (("text", "back", 4.5), ("quiet", "back", 4.5), ("text", "field", 4.5), ("line", "back", 3)):
                self.assertGreaterEqual(contrast(look[text], look[back]), least, f"{text} on {back} in {look}")

    def test_keyboard_and_screen_reader(self):
        self.assertIn(":focus-visible", PAGE)
        self.assertIn("aria-label", PAGE)
        self.assertIn('lang="en"', PAGE)


if __name__ == "__main__":
    unittest.main()
