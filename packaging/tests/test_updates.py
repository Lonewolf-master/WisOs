import hashlib
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


class Updates(unittest.TestCase):
    def test_changed_themes_get_a_new_number(self):
        """Otherwise an installed WisOs would never fetch the new themes."""
        number, known = (ROOT / "components/desktop/themes-version").read_text().split()
        self.assertRegex(number, r"^\d+$")
        self.assertEqual(hashlib.sha256((ROOT / "components/desktop/themes.sh").read_bytes()).hexdigest(), known,
                         "components/desktop/themes.sh changed: raise the number in components/desktop/themes-version and write its new sha256 there")

    def test_no_secret_key_is_in_the_project(self):
        for path in [path for folder in ("components", "platform", "image", "packaging", "tests") for path in (ROOT / folder).rglob("*")]:
            if path.is_file():
                self.assertNotIn(b"BEGIN PGP " + b"PRIVATE KEY", path.read_bytes(), path)

    def test_the_image_does_not_trust_a_practice_key(self):
        parts = re.search(r'packages\.sh" .*"\$VERSION" (.*)', (ROOT / "image/build.sh").read_text()).group(1)
        self.assertEqual(parts.split(), ["system", "engine", "speech", "themes"])
        known = re.search(r"^        (.+)\) \"\$part\" ;;", (ROOT / "packaging/packages.sh").read_text(), re.M).group(1).split(" | ")
        self.assertLessEqual(set(parts.split()), set(known), "packages.sh does not know this part")


if __name__ == "__main__":
    unittest.main()
