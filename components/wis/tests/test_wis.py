"""wis without a network: which place is chosen, and what it runs."""
import importlib.util
import io
import json
import sys
import tempfile
import unittest
from contextlib import redirect_stdout
from importlib.machinery import SourceFileLoader
from pathlib import Path
from unittest import mock

sys.dont_write_bytecode = True
TOOL = Path(__file__).parent.parent / "files/usr/bin/wis"


class Wis(unittest.TestCase):
    def setUp(self):
        work = tempfile.TemporaryDirectory()
        self.addCleanup(work.cleanup)
        self.work = Path(work.name)
        loader = SourceFileLoader("wis", str(TOOL))
        self.wis = importlib.util.module_from_spec(importlib.util.spec_from_loader("wis", loader))
        loader.exec_module(self.wis)
        self.wis.BRIDGES = self.work
        self.ran = []
        self.wis.run = lambda *words: self.ran.append([str(word) for word in words]) or 0
        self.wis.output = lambda *words: ""

    def places(self, **found):
        for place in self.wis.SOURCES:
            answer = found.get(place)
            effect = {"side_effect": answer} if isinstance(answer, type) else {"return_value": answer}
            patch = mock.patch.object(self.wis, f"in_{place}", **effect)
            patch.start()
            self.addCleanup(patch.stop)

    def wis_does(self, *words):
        with redirect_stdout(io.StringIO()) as said, mock.patch("os.geteuid", return_value=1000):
            self.wis.main(list(words))
        return said.getvalue()

    def test_what_fits_best_comes_first(self):
        self.places(wisos=("vlc", "Player"), arch=("vlc", "Player"))
        said = self.wis_does("install", "vlc", "-y")
        self.assertEqual(self.ran, [["sudo", "apt-get", "install", "-y", "vlc"]])
        self.assertIn("comes from WisOs", said)
        self.assertIn("Also in: Arch", said)

    def test_a_missing_linux_version_is_added(self):
        self.places(arch=("yazi", "Files"))
        self.wis_does("install", "yazi", "-y")
        self.assertEqual(self.ran, [["distrobridge", "create", "arch"], ["distrobridge", "install", "arch", "yazi"]])
        self.ran.clear()
        (self.work / "arch.json").write_text(json.dumps({"packages": ["yazi"]}))
        self.wis_does("install", "yazi", "-y")
        self.assertEqual(self.ran, [["distrobridge", "install", "arch", "yazi"]])

    def test_all_spellings_mean_the_same(self):
        self.places(flathub=("com.spotify.Client", "Music"))
        for words in (["install"], ["app", "install"], ["apt", "install"]):
            self.wis_does(*words, "Spotify", "-y")
        self.assertEqual(self.ran[1::2], [["flatpak", "install", "--user", "-y", "flathub", "com.spotify.Client"]] * 3)

    def test_not_found_and_no_answer_are_different(self):
        self.places()
        with self.assertRaisesRegex(self.wis.Problem, "similar names"):
            self.wis_does("install", "nothing", "-y")
        self.places(arch=self.wis.Unsure)
        with self.assertRaisesRegex(self.wis.Problem, "not every place answered"):
            self.wis_does("install", "nothing", "-y")
        self.assertEqual(self.ran, [])

    def test_no_question_means_no_install(self):
        self.places(wisos=("vlc", ""))
        with mock.patch("sys.stdin.isatty", return_value=False), self.assertRaises(self.wis.Problem):
            self.wis_does("install", "vlc")
        self.assertEqual(self.ran, [])

    def test_a_name_cannot_be_an_option_or_a_command(self):
        for bad in ("a;b", "$(x)", "a b", ".x"):
            with self.assertRaises(self.wis.Problem):
                self.wis_does("install", bad, "-y")
        self.assertEqual(self.ran, [])

    def test_files_go_to_the_right_part(self):
        for name, tool in (("a.EXE", self.wis.WINDOWS_APP), ("b.apk", "wisos-android"), ("c.deb", "sudo")):
            file = self.work / name
            file.write_bytes(b"x")
            self.wis_does("install", str(file))
            self.assertEqual(self.ran.pop()[0], tool)
        with self.assertRaises(self.wis.Problem):
            self.wis_does("install", str(self.work / "missing.exe"))

    def test_root_is_refused(self):
        with mock.patch("os.geteuid", return_value=0), self.assertRaisesRegex(self.wis.Problem, "without sudo"):
            self.wis.main(["install", "vlc"])

    def test_remove_asks_which_one(self):
        for linux in ("arch", "ubuntu"):
            (self.work / f"{linux}.json").write_text(json.dumps({"packages": ["gimp"]}))
        with self.assertRaisesRegex(self.wis.Problem, "--from arch or wis remove gimp --from ubuntu"):
            self.wis_does("remove", "gimp", "-y")
        self.wis_does("remove", "gimp", "-y", "--from", "arch")
        self.assertEqual(self.ran, [["distrobridge", "uninstall", "arch", "gimp"]])

    def test_one_failed_update_does_not_stop_the_rest(self):
        for linux in ("arch", "fedora"):
            (self.work / f"{linux}.json").write_text("{}")
        self.wis.run = lambda *words: self.ran.append(words) or int("arch" in words)
        with mock.patch.dict("os.environ", {"XDG_RUNTIME_DIR": str(self.work)}), mock.patch("shutil.which", return_value=None):
            said = self.wis_does("update")
        self.assertEqual(len(self.ran), 4)
        self.assertIn("FAILED Arch", said)
        self.assertIn("ok     Fedora", said)

    def test_the_app_store_gives_only_the_program_itself(self):
        hits = [{"app_id": "org.x.SpotifyHelper", "name": "Helper for Spotify"}, {"app_id": "--evil", "name": "spotify"},
                {"app_id": "com.spotify.Client", "name": "Spotify", "summary": "Music"}]
        with mock.patch.object(self.wis, "ask", return_value={"hits": hits}), mock.patch("shutil.which", return_value="/x"):
            self.assertEqual(self.wis.in_flathub("spotify"), ("com.spotify.Client", "Music"))
            self.assertIsNone(self.wis.in_flathub("helper"))

    def window(self, *answers):
        """Runs the window with these answers of the user; returns what was shown."""
        shown, left = [], list(answers)

        def dialog(*words):
            shown.append(words)
            return left.pop(0) if words[0] in ("--inputbox", "--menu") else ""
        with mock.patch.object(self.wis, "dialog", dialog), mock.patch.object(self.wis, "Busy"), mock.patch("os.geteuid", return_value=1000):
            self.wis.main(["window"])
        return shown

    def test_the_window_finds_by_everyday_words(self):
        self.places()
        with mock.patch.object(self.wis, "store", return_value=[("org.gnome.Shotwell", "Shotwell", "Photos\x1b[2J")]):
            shown = self.window("photo editor", "0")
        self.assertIn(["flatpak", "install", "--user", "-y", "flathub", "org.gnome.Shotwell"], self.ran)
        self.assertNotIn("\x1b", "".join(shown[1]))
        self.assertIn("is installed", shown[-1][1])

    def test_the_window_offers_what_does_the_same_work(self):
        self.places()
        self.wis.ALTERNATIVES = Path(__file__).resolve().parents[2] / "windows/files/usr/share/wisos/windows/alternatives.json"
        with mock.patch.object(self.wis, "store", return_value=[("org.gimp.GIMP", "GIMP", "Images")]):
            rows, silent = self.wis.suggestions("Photoshop")
        self.assertEqual([row[1] for row in rows], ["org.gimp.GIMP"])  # once, not twice
        self.assertIn("same work as Photoshop", rows[0][3])
        self.assertEqual(silent, [])

    def test_the_window_asks_for_the_password_on_the_screen(self):
        self.places(wisos=("vlc", "Player"))
        with mock.patch.object(self.wis, "store", return_value=[]):
            self.window("vlc", "0")
        self.assertEqual(self.ran[0][:2] + self.ran[0][-4:], ["pkexec", "env", "apt-get", "install", "-y", "vlc"])

    def test_removing_in_the_window(self):
        rows = [("Paint", "Windows", ["/x/windows-app", "remove", "wisos-windows-paint-1-paint"]), ("Shotwell", "the app store", ["flatpak", "x"])]
        for answers, removed in ((["0", ""], True), (["0", None], False), ([None], False)):
            answers = iter(answers)
            asked = []

            def dialog(*words, answers=answers, asked=asked):
                asked.append(words)
                return next(answers, None)

            with mock.patch.object(self.wis, "added", return_value=rows), mock.patch.object(self.wis, "dialog", dialog), \
                    mock.patch.object(self.wis, "Busy"), mock.patch.object(self.wis, "run", return_value=0) as run:
                self.assertEqual(self.wis.remove_window(), 0)
            self.assertEqual(run.called, removed)
            if removed:
                self.assertEqual(run.call_args.args, tuple(rows[0][2]))
                self.assertIn("saved games", asked[1][1])  # says what is lost

    def test_cancel_installs_nothing(self):
        self.places(wisos=("vlc", "Player"))
        with mock.patch.object(self.wis, "store", side_effect=self.wis.Unsure):
            self.window("vlc", None, None)
            self.window("", )
        self.assertEqual(self.ran, [])

    def test_the_window_says_when_there_is_no_internet(self):
        self.places(ubuntu=self.wis.Unsure)
        with mock.patch.object(self.wis, "store", side_effect=self.wis.Unsure):
            shown = self.window("something", None)
        self.assertIn("internet", shown[1][1])

    def test_descriptions_cannot_control_the_screen(self):
        self.assertEqual(self.wis.clean("a\x1b[2J\nb"), "a [2J b")


if __name__ == "__main__":
    unittest.main()
