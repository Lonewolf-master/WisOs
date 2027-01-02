import contextlib
import io
import importlib.machinery
import importlib.util
import json
import tempfile
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent.parent
loader = importlib.machinery.SourceFileLoader("hwcheck", str(HERE / "wisos-hwcheck"))
loader_spec = importlib.util.spec_from_loader("hwcheck", loader)
hw = importlib.util.module_from_spec(loader_spec)
loader.exec_module(hw)
FEATURES = json.loads((HERE / "features.json").read_text())["features"]


def pc(**changes):
    facts = {"arch": "x86_64", "cores": 8, "ram": 31.0, "disk_name": "nvme0n1", "disk": 476.0,
             "cpu_virtualization": True, "kvm": True}
    return {**facts, **changes}


def verdicts(facts):
    return {r["id"]: r["verdict"] for r in hw.evaluate(facts, FEATURES)["features"]}


class Profiles(unittest.TestCase):
    def test_strong_pc_gets_everything_except_macos(self):
        v = verdicts(pc())
        self.assertEqual(v.pop("macos_vm"), "locked")
        self.assertEqual(set(v.values()), {"fits"})

    def test_the_list_for_people_does_not_promise_macos(self):
        for one in (pc(ram=3.8, cores=2), pc(ram=64.0, cores=16, disk=2000.0)):
            shown = io.StringIO()
            with contextlib.redirect_stdout(shown):
                hw.show(hw.evaluate(one, FEATURES))
            self.assertIn("Android", shown.getvalue())
            self.assertNotIn("macos", shown.getvalue().lower())

    def test_an_installed_wisos_does_not_say_it_cannot_be_installed(self):
        for installed, said in ((False, True), (True, False)):
            shown = io.StringIO()
            with contextlib.redirect_stdout(shown):
                hw.show(hw.evaluate(pc(ram=3.8, cores=2), FEATURES), installed)
            self.assertEqual("cannot be installed" in shown.getvalue(), said)
            self.assertEqual("less than WisOs needs" in shown.getvalue(), not said)

    def test_macos_stays_locked_on_any_hardware(self):
        self.assertEqual(verdicts(pc(ram=3.8, cores=2))["macos_vm"], "locked")
        self.assertEqual(verdicts(pc(ram=512.0, cores=64, disk=9000.0))["macos_vm"], "locked")

    def test_8gb_pc_gets_windows_programs_with_four_threads(self):
        v = verdicts(pc(ram=7.5, cores=4, disk=238.0))
        self.assertEqual((v["os"], v["agents"], v["windows_vm"]), ("fits", "fits", "fits"))
        self.assertEqual(verdicts(pc(ram=7.5, cores=2, disk=238.0))["windows_vm"], "blocked")

    def test_small_disk_gets_os_only_plus_what_fits(self):
        v = verdicts(pc(disk=40.0))
        self.assertEqual((v["os"], v["android"], v["windows_vm"]), ("fits", "blocked", "blocked"))

    def test_one_feature_can_be_checked_alone(self):
        import subprocess
        def ask(facts, *extra):
            with tempfile.NamedTemporaryFile("w", suffix=".json") as f:
                json.dump(facts, f)
                f.flush()
                return subprocess.run([HERE / "wisos-hwcheck", "--facts", f.name, *extra],
                                      capture_output=True, text=True)
        self.assertEqual(ask(pc(), "--feature", "android").returncode, 0)  # its download is a note, not a block
        self.assertEqual(ask(pc(), "--feature", "nonsense").returncode, 1)
        self.assertEqual(ask(pc(), "--feature", "macos_vm").returncode, 2)
        self.assertEqual(ask(pc(), "--feature", "agents").returncode, 2)  # planned, not built yet
        small = ask(pc(ram=3.7), "--feature", "android", "--ignore-disk")
        self.assertEqual(small.returncode, 2)
        self.assertIn("RAM", small.stdout)
        # The live preview installs nothing, so a PC without a disk may still try it.
        self.assertEqual(ask(pc(disk=0), "--feature", "android").returncode, 2)
        self.assertEqual(ask(pc(disk=0), "--feature", "android", "--ignore-disk").returncode, 0)

    def test_disk_space_is_not_counted_twice(self):
        # 32+1+12+10 = 55 GiB used first; a 100 GiB disk leaves 35, not enough for the 40 of Windows.
        self.assertEqual(verdicts(pc(disk=100.0))["windows_vm"], "blocked")
        self.assertEqual(verdicts(pc(disk=120.0))["windows_vm"], "fits")

    def test_too_little_ram_blocks_everything(self):
        result = hw.evaluate(pc(ram=3.7), FEATURES)
        self.assertFalse(result["supported"])
        self.assertEqual({r["verdict"] for r in result["features"] if r["id"] != "macos_vm"}, {"blocked"})

    def test_other_processor_types_are_blocked(self):
        self.assertFalse(hw.evaluate(pc(arch="riscv64"), FEATURES)["supported"])
        # WisOs itself runs on ARM64. A part that nobody tried there stays blocked.
        arm = hw.evaluate(pc(arch="aarch64"), FEATURES)
        self.assertTrue(arm["supported"])
        self.assertEqual([one["id"] for one in arm["features"] if one["verdict"] == "fits"], ["os"])

    def test_virtualization_advice(self):
        def reason(**k):
            return next(r for r in hw.evaluate(pc(kvm=False, **k), FEATURES)["features"]
                        if r["id"] == "windows_vm")["reasons"][0]
        self.assertIn("BIOS", reason())
        self.assertIn("does not offer", reason(cpu_virtualization=False))

    def test_warns_when_vm_and_agents_compete(self):
        self.assertTrue(hw.evaluate(pc(ram=15.5), FEATURES)["notes"])
        self.assertFalse(hw.evaluate(pc(), FEATURES)["notes"])


class InstallerPage(unittest.TestCase):
    def page(self, **changes):
        return hw.installer_page(hw.evaluate(pc(**changes), FEATURES))

    def test_only_finished_features_that_fit_are_offered(self):
        self.assertEqual([i["id"] for i in self.page()["items"]], ["none", "android"])
        self.assertEqual([i["id"] for i in self.page(disk=40.0)["items"]], ["none"])

    def test_blocked_features_come_with_a_reason(self):
        text = self.page(cores=2)["items"][0]["description"]
        self.assertIn("Windows programs: needs 4 CPU threads, found 2", text)

    def test_macos_is_never_mentioned(self):
        for ram in (7.5, 64.0):
            self.assertNotIn("macos", json.dumps(self.page(ram=ram)).lower())


class ReadingHardware(unittest.TestCase):
    def fake_root(self, tmp):
        root = Path(tmp)
        for path, text in {"proc/meminfo": "MemTotal:       16000000 kB\n",
                           "proc/cpuinfo": "processor : 0\nflags : fpu vmx sse\n",
                           "sys/block/sda/size": "500118192\n", "sys/block/sdb/size": "62500000\n",
                           "sys/block/loop0/size": "999999999999\n"}.items():
            (root / path).parent.mkdir(parents=True, exist_ok=True)
            (root / path).write_text(text)
        return root

    def test_reads_a_pc(self):
        with tempfile.TemporaryDirectory() as tmp:
            facts = hw.read_facts(root=self.fake_root(tmp))
        self.assertEqual((facts["disk_name"], facts["ram"]), ("sda", 15.3))
        self.assertTrue(facts["cpu_virtualization"])
        self.assertFalse(facts["kvm"])

    def test_chosen_disk_and_wrong_disk(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = self.fake_root(tmp)
            self.assertEqual(hw.read_facts("/dev/sdb", root)["disk_name"], "sdb")
            with self.assertRaises(ValueError):
                hw.read_facts("sdz", root)


if __name__ == "__main__":
    unittest.main()
