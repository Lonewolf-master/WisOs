"""DistroBridge without Podman: settings, menu entries and safety."""
import importlib.util
import json
import socket
import sys
import tempfile
import unittest
from importlib.machinery import SourceFileLoader
from pathlib import Path
from unittest import mock

sys.dont_write_bytecode = True
TOOL = Path(__file__).parent.parent / "os/config/includes.chroot/usr/bin/distrobridge"
EDITOR = "[Desktop Entry]\nType=Application\nName=Editor\nExec=editor --new %U\nIcon=editor\nMimeType=text/plain;\n"


class DistroBridge(unittest.TestCase):
    def setUp(self):
        work = tempfile.TemporaryDirectory()
        self.addCleanup(work.cleanup)
        self.work = Path(work.name)
        loader = SourceFileLoader("distrobridge", str(TOOL))
        self.tool = importlib.util.module_from_spec(importlib.util.spec_from_loader("distrobridge", loader))
        loader.exec_module(self.tool)
        for name in ("BASE", "MENU", "ICONS", "CONFIG", "RUNTIME", "HOST_MENU"):
            place = self.work / name.lower()
            place.mkdir()
            setattr(self.tool, name, place)

    def linux(self, name, linux="debian", programs=(), **more):
        settings = {"linux": linux, "image": "x", "home": True, "graphics": True, "hidden": [], "packages": [], **more}
        (self.tool.CONFIG / f"{name}.json").write_text(json.dumps(settings))
        folder = self.tool.BASE / name / "programs"
        folder.mkdir(parents=True)
        for ident, text in dict(programs).items():
            (folder / f"{ident}.desktop").write_text(text)

    def test_the_same_program_twice_gets_the_linux_name(self):
        self.linux("debian", programs={"editor": EDITOR})
        self.assertEqual(self.tool.refresh(), ["distrobridge-debian-editor"])
        entry = self.tool.MENU / "distrobridge-debian-editor.desktop"
        self.assertIn("Name=Editor\n", entry.read_text())
        self.linux("arch", "arch", programs={"editor": EDITOR})
        self.tool.refresh()
        self.assertIn("Name=Editor (Debian 13)\n", entry.read_text())
        self.assertIn("Name=Editor (Arch)\n", (self.tool.MENU / "distrobridge-arch-editor.desktop").read_text())

    def test_hidden_and_removed_programs_leave_the_menu(self):
        other = self.tool.MENU / "firefox.desktop"
        other.write_text(EDITOR)
        self.linux("debian", programs={"editor": EDITOR}, hidden=["editor"])
        (self.tool.MENU / "distrobridge-gone-editor.desktop").write_text(EDITOR)
        self.assertEqual(self.tool.refresh(), [])
        self.assertEqual(list(self.tool.MENU.glob("*.desktop")), [other])

    def test_a_menu_entry_cannot_smuggle_a_command(self):
        bad = EDITOR.replace("editor --new %U", "sh -c 'rm -rf /' %U").replace("Name=Editor", "Name=Editor\n Exec=evil")
        self.linux("debian", programs={"editor": bad})
        self.tool.refresh()
        text = (self.tool.MENU / "distrobridge-debian-editor.desktop").read_text()
        commands = [line for line in text.splitlines() if line.startswith("Exec")]
        self.assertEqual(commands, ["Exec=/usr/bin/distrobridge open debian editor %U"])

    def test_only_real_programs_reach_the_menu(self):
        for extra in ("NoDisplay=true\n", "Hidden=true\n", "Terminal=true\n"):
            self.assertIsNone(self.tool.entry(EDITOR + extra))
        self.assertIsNone(self.tool.entry("rubbish"))
        self.assertIsNone(self.tool.entry(""))

    def test_files_go_where_the_program_wants_them(self):
        self.assertEqual(self.tool.command("a --x %U", ["1 2", "3"]), ["a", "--x", "1 2", "3"])
        self.assertEqual(self.tool.command('"/opt/my app/a" %f', ["1", "2"]), ["/opt/my app/a", "1"])
        self.assertEqual(self.tool.command("a %i --name=%c 5%%", []), ["a", "--name=", "5%"])

    def test_an_option_is_not_a_program_name(self):
        self.linux("debian")
        with mock.patch.object(self.tool, "ready", return_value=self.tool.load("debian")), \
                mock.patch.object(self.tool, "as_root") as ran:
            for bad in ("--allow-unauthenticated", "a b", "a;b", ""):
                with self.assertRaises(self.tool.Problem):
                    self.tool.packages("debian", "install", [bad])
            ran.assert_not_called()

    def test_names_cannot_leave_the_folder(self):
        for bad in ("../x", "A", "", "a/b", "-x"):
            with self.assertRaises(self.tool.Problem):
                self.tool.load(bad)

    def test_a_failed_start_leaves_nothing(self):
        with mock.patch.object(self.tool, "podman") as ran, \
                mock.patch.object(self.tool, "build", side_effect=self.tool.Problem("no")):
            ran.return_value.returncode = 0
            with self.assertRaises(self.tool.Problem):
                self.tool.make("debian", {"image": "x"})
        self.assertIn("rm", ran.call_args.args)
        self.assertEqual(self.tool.everyone(), [])

    def test_the_container_gets_few_rights_and_no_session_switches(self):
        with mock.patch.object(self.tool, "quiet") as ran:
            self.tool.build("debian", {"image": "x", "home": False, "graphics": False})
        words = " ".join(map(str, ran.call_args.args))
        self.assertNotIn("--privileged", words)
        self.assertNotIn("podman.sock", words)
        self.assertIn("--cap-drop all --security-opt no-new-privileges", words)
        self.assertIn(f"{self.tool.BASE}/debian/home:{self.tool.HOME}", words)
        self.assertNotIn(f"{self.tool.RUNTIME}:", words)

    def test_only_screen_and_sound_are_shared(self):
        for name in ("bus", "wayland-0", "pulse/native"):
            place = self.tool.RUNTIME / name
            place.parent.mkdir(exist_ok=True)
            with socket.socket(socket.AF_UNIX) as one:
                one.bind(str(place))
        with mock.patch.dict("os.environ", {"WAYLAND_DISPLAY": "wayland-0", "XAUTHORITY": "/none"}):
            for _ in range(2):  # signing in again must work too
                folder = self.tool.share_session("debian")
        self.assertEqual(sorted(str(one.relative_to(folder)) for one in folder.rglob("*")), ["pulse", "pulse/native", "wayland-0"])


if __name__ == "__main__":
    unittest.main()
