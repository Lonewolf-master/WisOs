import hashlib
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


class Updates(unittest.TestCase):
    def test_changed_themes_get_a_new_number(self):
        """Otherwise an installed WisOs would never fetch the new themes."""
        number, known = (ROOT / "os/themes-version").read_text().split()
        self.assertRegex(number, r"^\d+$")
        self.assertEqual(hashlib.sha256((ROOT / "os/themes.sh").read_bytes()).hexdigest(), known,
                         "os/themes.sh changed: raise the number in os/themes-version and write its new sha256 there")

    def test_no_secret_key_is_in_the_project(self):
        for path in [*(ROOT / "os").rglob("*"), *(ROOT / "tests").rglob("*")]:
            if path.is_file():
                self.assertNotIn(b"BEGIN PGP " + b"PRIVATE KEY", path.read_bytes(), path)

    def test_the_image_does_not_trust_a_practice_key(self):
        parts = re.search(r'packages\.sh" .*"\$VERSION" (.*)', (ROOT / "os/build.sh").read_text()).group(1)
        self.assertEqual(parts.split(), ["system", "themes"])


if __name__ == "__main__":
    unittest.main()
