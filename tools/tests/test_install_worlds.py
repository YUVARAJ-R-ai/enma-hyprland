import json
import pathlib
import shutil
import subprocess
import sys
import tempfile
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


@unittest.skipUnless(shutil.which("git"), "needs git")
class InstallWorlds(unittest.TestCase):
    """The owner-run installer, on a small stand-in repo and config in temporary folders."""

    def setUp(self):
        t = tempfile.TemporaryDirectory()
        self.addCleanup(t.cleanup)
        tmp = pathlib.Path(t.name).resolve()
        self.config, self.data, repo = tmp / "config", tmp / "data/worlds", tmp / "repo"
        for d in (self.config, repo / "tools", repo / "nix/diffs", repo / "dist/worlds/loki"):
            d.mkdir(parents=True)
        self.tool = shutil.copy(ROOT / "tools/install-worlds", repo / "tools")
        (repo / "dist/worlds/index.json").write_text('["loki"]')
        (repo / "dist/worlds/loki/world.json").write_text("{}")
        (repo / "nix/diffs/12-worlds-install.patch").write_text(
            "diff --git a/flake.nix b/flake.nix\n--- a/flake.nix\n+++ b/flake.nix\n@@ -2,3 +2,3 @@\n one\n-two\n+os-rise\n three\n")
        self.flake = self.config / "flake.nix"
        self.flake.write_text("top\nmine\none\ntwo\nthree\nend\n")   # an extra line of the owner's: the patch still fits

    def run_tool(self, *args, answer="yes\n"):
        return subprocess.run([sys.executable, self.tool, "--config", self.config, "--data", self.data, *args],
                              input=answer, capture_output=True, text=True, timeout=30)

    def test_dry_run_and_no_change_nothing(self):
        for r in (self.run_tool("--dry-run"), self.run_tool(answer="no\n"), self.run_tool(answer="")):
            self.assertEqual(r.returncode, 0, r.stderr)
            self.assertIn("othing was changed", r.stdout)
            self.assertFalse(self.data.exists())
            self.assertIn("two", self.flake.read_text())

    def test_install_then_only_the_worlds(self):
        self.data.mkdir(parents=True)
        (self.data / "index.json").write_text('["mine", "loki"]')
        r = self.run_tool()
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertIn("nixos-rebuild boot", r.stdout)
        self.assertEqual(self.flake.read_text(), "top\nmine\none\nos-rise\nthree\nend\n")
        # Later patches changed the lines around it: the worlds still go in, and the config is left alone.
        self.flake.write_text("os-rise, but every other line is new\n")
        (self.data / "loki/world.json").unlink()
        r = self.run_tool()
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertNotIn("nixos-rebuild", r.stdout)
        self.assertEqual(self.flake.read_text(), "os-rise, but every other line is new\n")
        self.assertEqual(json.loads((self.data / "index.json").read_text()), ["loki", "mine"])
        self.assertTrue((self.data / "loki/world.json").is_file())

    def test_patch_that_does_not_fit(self):
        self.flake.write_text("something else\n")
        r = self.run_tool()
        self.assertNotEqual(r.returncode, 0)
        self.assertIn("Nothing was changed", r.stderr)
        self.assertFalse(self.data.exists())
