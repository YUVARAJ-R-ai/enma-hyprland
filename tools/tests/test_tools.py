import json
import pathlib
import subprocess
import sys
import tempfile
import unittest

TOOLS = pathlib.Path(__file__).resolve().parents[1]


class NestedHarness(unittest.TestCase):
    """tools/os-rise-nested is owner-run; --dry-run must show exactly what it would do and run nothing."""

    def run_dry(self, *args):
        r = subprocess.run(["bash", str(TOOLS / "os-rise-nested"), "--dry-run", *args], capture_output=True, text=True, timeout=30)
        self.assertEqual(r.returncode, 0, r.stderr)
        return r.stdout

    def test_dry_run_commands(self):
        out = self.run_dry()
        self.assertIn("Hyprland -c", out)
        self.assertIn("qs -p", out)
        self.assertIn("OS_RISE_SETTINGS=", out)

    def test_dry_run_never_uses_real_config(self):
        out = self.run_dry()
        self.assertNotIn(str(pathlib.Path.home() / ".config/os-rise"), out)

    def test_only_disables_others(self):
        out = self.run_dry("--only", "stamp")
        settings = json.loads(out.split("SETTINGS-JSON:", 1)[1].strip().splitlines()[0])
        mods = settings["modules"]
        self.assertTrue(mods["stamp"]["enabled"])
        self.assertFalse(mods["bar"]["enabled"])
        self.assertFalse(mods["menu"]["enabled"])

    def test_nested_keys_never_use_super(self):
        """The outer session owns Super: the nested instance must bind on Alt only."""
        conf = (TOOLS / "nested/hyprland.conf.in").read_text()
        self.assertIn("$mod = ALT", conf)
        self.assertFalse([l for l in conf.splitlines() if l.startswith("bind") and "SUPER" in l])
        self.assertIn("global, os-rise:cmdline", conf)
        self.assertIn("QML_IMPORT_PATH=@Q3D@", conf)

    def test_nested_has_no_popups_or_fixed_size(self):
        """Seen in the first real nested run: the donation popup covered the cockpit, a fixed 1280x800 cropped it."""
        conf = (TOOLS / "nested/hyprland.conf.in").read_text()
        self.assertIn("no_donation_nag = true", conf)
        self.assertNotIn("1280x800", conf)

    def test_only_unknown_module(self):
        r = subprocess.run(["bash", str(TOOLS / "os-rise-nested"), "--dry-run", "--only", "zzz"], capture_output=True, text=True)
        self.assertNotEqual(r.returncode, 0)
        self.assertIn("unknown module", r.stderr)

    def test_safe(self):
        out = self.run_dry("--safe")
        settings = json.loads(out.split("SETTINGS-JSON:", 1)[1].strip().splitlines()[0])
        self.assertTrue(settings["safeMode"])


class BatterySampler(unittest.TestCase):
    """tools/measure-battery only reads sysfs; tested against a fake tree."""

    def fake(self, files):
        d = tempfile.TemporaryDirectory()
        root = pathlib.Path(d.name)
        for rel, text in files.items():
            p = root / rel
            p.parent.mkdir(parents=True, exist_ok=True)
            p.write_text(text)
        self.addCleanup(d.cleanup)
        return root

    def run_tool(self, root):
        return subprocess.run(
            [sys.executable, str(TOOLS / "measure-battery"), "--seconds", "2", "--interval", "0.01", "--sysfs", str(root)],
            capture_output=True, text=True, timeout=30,
        )

    def test_power_now(self):
        root = self.fake({
            "class/power_supply/BAT0/power_now": "7500000\n",
            "class/power_supply/BAT0/status": "Discharging\n",
            "firmware/acpi/platform_profile": "quiet\n",
        })
        r = self.run_tool(root)
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertIn("mean 7.50 W", r.stdout)
        self.assertIn("platform_profile: quiet", r.stdout)
        self.assertIn("status: Discharging", r.stdout)

    def test_current_times_voltage(self):
        root = self.fake({
            "class/power_supply/BAT1/current_now": "1000000\n",
            "class/power_supply/BAT1/voltage_now": "12000000\n",
        })
        r = self.run_tool(root)
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertIn("mean 12.00 W", r.stdout)

    def test_no_battery(self):
        r = self.run_tool(self.fake({"class/power_supply/AC/online": "1\n"}))
        self.assertNotEqual(r.returncode, 0)
        self.assertIn("no battery", r.stderr)
