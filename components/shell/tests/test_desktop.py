import json
import os
import re
import shutil
import subprocess
import tempfile
import time
import unittest
from pathlib import Path

TOOL = Path(__file__).resolve().parent.parent / "files/usr/lib/wisos/desktop"


class Desktop(unittest.TestCase):
    def start(self, chosen=None, default="waterline", crashes=0, engine=True):
        with tempfile.TemporaryDirectory() as tmp:
            home = Path(tmp)
            (home / "bin").mkdir()
            for name in ("plasmashell", *(["quickshell"] if engine else [])):
                (home / "bin" / name).write_text(f'#!/bin/sh\necho {name} "$@"\n')
                (home / "bin" / name).chmod(0o755)
            for name in ("bash", "cat", "date", "tail", "sleep", "touch"):
                (home / "bin" / name).symlink_to(f"/usr/bin/{name}")
            (home / "waterline.qml").touch()
            (home / "default").write_text(default + "\n")
            if chosen is not None:
                (home / "wisos-desktop").write_text(chosen + "\n")
            (home / "wisos-desktop-starts").write_text(f"{int(time.time())}\n" * crashes)
            env = {"PATH": str(home / "bin"), "HOME": tmp, "XDG_RUNTIME_DIR": tmp, "XDG_CONFIG_HOME": tmp,
                   "WISOS_SHELLS": tmp, "WISOS_DEFAULT_DESKTOP": str(home / "default")}
            return subprocess.run(["/usr/bin/bash", TOOL], env=env, capture_output=True, text=True, timeout=20).stdout.split()[0]

    def test_waterline_is_what_a_new_user_gets(self):
        self.assertEqual(self.start(), "quickshell")

    def test_the_users_choice_wins(self):
        self.assertEqual(self.start(chosen="side"), "plasmashell")
        self.assertEqual(self.start(chosen="waterline", default="side"), "quickshell")

    def test_kde_comes_after_repeated_crashes(self):
        self.assertEqual(self.start(crashes=3), "quickshell")
        self.assertEqual(self.start(crashes=4), "plasmashell")

    def test_kde_comes_when_ours_is_missing_or_the_choice_is_odd(self):
        self.assertEqual(self.start(engine=False), "plasmashell")
        self.assertEqual(self.start(chosen="../../evil"), "plasmashell")


SHELL = TOOL.parents[2] / "share/wisos/shell"


class Designs(unittest.TestCase):
    """One set of functions; a design is only a face on top of it (founder, 1 January 2027)."""

    def test_only_shared_functions_touch_the_system(self):
        for one in SHELL.glob("*.qml"):
            text = one.read_text()
            if not text.count("pragma Singleton"):
                self.assertNotRegex(text, r"execDetached|\bProcess \{|FileView \{|TasksModel \{", one.name)

    def test_functions_have_allowed_names(self):
        """Qt keeps these names for itself. One such function once kept every window from opening."""
        for one in SHELL.glob("*.qml"):
            self.assertNotRegex(one.read_text(), r"(?m)^ +function (print|gc|eval|escape|unescape|parseInt|parseFloat|isNaN|isFinite|(en|de)codeURI(Component)?|qsTr\w*|[A-Z]\w*)\(", one.name)

    def test_no_button_opens_the_settings_of_kde(self):
        for file in sorted(SHELL.glob("*.qml")):
            self.assertNotIn('"systemsettings"', file.read_text(), file.name)

    def test_nothing_hides_our_colours(self):
        """These modules have a "Theme" of their own; without another name it takes the place of ours."""
        for one in SHELL.glob("*.qml"):
            self.assertNotRegex(one.read_text(), r"(?m)^import org\.kde\.(syntaxhighlighting|kirigami)\b(?!.* as )", one.name)

    def test_orders_from_outside_have_free_names(self):
        """Quickshell's command line takes some words for its own, so such an order never arrives."""
        for one in SHELL.glob("*.qml"):
            for block in one.read_text().split("IpcHandler {")[1:]:
                self.assertNotRegex(block.split("\n    }\n")[0], r"function (show|call|listen|prop|wait)\(", one.name)

    def test_nothing_qt_cannot_read(self):
        """Qt 6 does not know "flatMap" and its like, stops at "??=" and crashes at "list[name]?.()"; either one keeps the desktop from starting."""
        for one in [*SHELL.glob("*.qml"), *SHELL.glob("*.js")]:
            self.assertNotRegex(one.read_text(), r"\?\?=|\|\|=|&&=|\]\?\.\(|\.(flatMap|flat|replaceAll|matchAll|toSorted|toReversed|findLast)\(|structuredClone|fromEntries|\\p\{", one.name)

    def test_wifi_goes_through_our_own_engine(self):
        """Quickshell 0.3.0 reads an access point after it is gone: a network out of reach then ends the whole desktop."""
        for one in SHELL.glob("*.qml"):
            self.assertNotIn("Quickshell.Networking", one.read_text(), one.name)

    def test_every_shared_function_that_is_called_exists(self):
        """A wrong name loads without a word and fails only when somebody clicks."""
        shared = {one.stem: one.read_text() for one in SHELL.glob("*.qml") if "pragma Singleton" in one.read_text()}
        windows = {one.stem for one in SHELL.glob("*.qml")} - set(shared)
        wrong = []
        for one in SHELL.glob("*.qml"):
            code = re.sub(r"(?m)//.*$", "", one.read_text())
            for name, member in re.findall(r"(?<![\w.\"/])([A-Z]\w+)\.([a-z]\w*)", code):
                if name in windows:
                    wrong.append(f"{one.name}: {name}.{member}, but {name} is not shared")
                elif name in shared and not re.search(rf"\b(function|signal|property [\w<>.]+)\s+{member}\b", shared[name]):
                    wrong.append(f"{one.name}: {name}.{member}")
        self.assertEqual(sorted(set(wrong)), [])

    def test_no_part_is_called_like_an_edge(self):
        """In a list "left.width" asks the edge of that one thing, not the part named left: all days of a month lay on one spot."""
        for file in [*SHELL.glob("*.qml"), *(SHELL.parents[6] / "components/desktop/files").rglob("*.qml")]:
            for number, line in enumerate(file.read_text().split("\n"), 1):
                self.assertNotRegex(line.split("//")[0], r'(?<![.\w"])(left|right|top|bottom|baseline)\.(?!\w*:|(left|right|top|bottom)\b)[a-z]', f"{file.name}:{number}")

    def test_every_part_has_its_own_name(self):
        """Two parts with one name in a file: then the desktop does not open."""
        for file in SHELL.glob("*.qml"):
            names = re.findall(r"^\s*id: (\w+)$", file.read_text(), re.M)
            # Each of these stands in a list of its own, where Qt allows it.
            fine = {"Gallery.qml": ["one"], "Programs.qml": ["picture"]}.get(file.name, [])
            self.assertEqual(sorted({one for one in names if names.count(one) > 1}), fine, file.name)

    def test_the_lock_screen_draws_from_files(self):
        """KDE's program for it blocks drawings that stand in the code, so the buttons were empty."""
        folder = SHELL.parents[6] / "components/desktop/files/usr/share/plasma/shells/org.wisos.lock/contents/lockscreen"
        for file in folder.glob("*.qml"):
            self.assertNotIn("data:image", file.read_text(), file.name)
        for name in ("song", "song-before", "song-play", "song-pause", "song-next"):
            self.assertTrue((folder / f"{name}.svg").is_file(), name)

    def test_no_value_has_a_name_that_qt_keeps(self):
        """An Item has these already and they cannot be replaced: the window then does not open at all."""
        kept = "left|right|top|bottom|baseline|horizontalCenter|verticalCenter|data|children|state|states|parent|x|y|z|width|height|opacity|enabled|visible|clip|focus|scale|rotation|smooth|layer|anchors"
        # A window and a plain object do not have them.
        for one in set(SHELL.glob("*.qml")) - {SHELL / "Line.qml", SHELL / "Swell.qml"}:
            self.assertNotRegex(one.read_text(), rf"(?m)^\s*(required |readonly )*property (alias |[\w<>]+ )({kept})\b", one.name)

    @unittest.skipUnless(shutil.which("node"), "needs node to draw")
    def test_every_widget_draws_in_every_look_and_colour(self):
        done = subprocess.run(["node", Path(__file__).parent / "widgets_check.js", SHELL / "widgets.js"], capture_output=True, text=True)
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)

    @unittest.skipUnless(shutil.which("node"), "needs node to draw")
    def test_every_shape_of_the_island_is_whole(self):
        done = subprocess.run(["node", Path(__file__).parent / "island_check.js", SHELL / "island.js"], capture_output=True, text=True)
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)

    def test_the_day_of_the_lake_is_complete(self):
        lake = SHELL.parent / "scenes/lake"
        self.assertEqual(sorted(one.name for one in lake.iterdir()), [f"{i:03}.webp" for i in range(144)])

    def test_every_design_answers_the_same_commands(self):
        designs = sorted(one.stem for one in SHELL.glob("[a-z]*.qml") if "pragma AppId" not in one.read_text())
        self.assertEqual(designs, ["horizon", "waterline"])
        for one in designs:
            self.assertIn("Ground {", (SHELL / f"{one}.qml").read_text())

    def test_settings_has_every_section_of_the_specification(self):
        pages = json.loads((SHELL / "settings.json").read_text())
        self.assertEqual(len(pages), 20)
        self.assertEqual(len({page["id"] for page in pages}), 20)
        parts = (SHELL / "SettingsPart.qml").read_text()
        for page in pages:
            self.assertTrue(page["own"] or page["rows"], page["id"])
            if page["own"]:
                self.assertIn(f"            {page['own']}: ", parts)
            for row in page["rows"]:
                self.assertNotRegex(row["name"], r"(?i)kde|plasma|debian|linux")
                self.assertRegex(row.get("kcm") or row["app"], r"^[A-Za-z0-9_.-]+$")


class FileQuestions(unittest.TestCase):
    """KDE's engine for files must ask in our window, wherever we use it."""

    def test_every_window_with_the_engine_replaces_who_asks(self):
        shell = Path(__file__).resolve().parents[1] / "files/usr/share/wisos/shell"
        users = [one for one in shell.glob("*.qml") if "FolderModel {" in one.read_text()]
        self.assertGreaterEqual(len(users), 3)
        for one in users:
            self.assertIn("import org.wisos.copies\n", one.read_text(), one.name)

    def test_the_first_answer_loses_nothing(self):
        code = (Path(__file__).resolve().parents[2] / "engine/qt/copies/copies.cpp").read_text()
        rows = code[code.index("askUserRename(") : code.index("askUserSkip(")]
        self.assertLess(rows.index('row("both"'), rows.index('row("replace"'))
        self.assertIn("all.value(said, KIO::Result_Cancel)", rows)


if __name__ == "__main__":
    unittest.main()
