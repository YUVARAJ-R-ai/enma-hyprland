import contextlib
import importlib.util
import io
import json
import os
import pathlib
import shutil
import subprocess
import sys
import tempfile
import time
import unittest
from unittest import mock

SCRIPT = pathlib.Path(__file__).resolve().parents[2] / "shell/services/storage/storehouse.py"


def load(home):
    """The script as a module, looking at a made-up home."""
    spec = importlib.util.spec_from_file_location("storehouse", SCRIPT)
    m = importlib.util.module_from_spec(spec)
    with mock.patch.dict(os.environ, {"HOME": str(home), "XDG_CACHE_HOME": str(home / ".cache"), "OS_RISE_PROJECT_ROOTS": str(home / "none"), "PATH": "/nonexistent"}):
        spec.loader.exec_module(m)
    return m


class StorehouseTests(unittest.TestCase):
    path = "/nonexistent"

    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.home = pathlib.Path(self.tmp.name) / "home"
        self.root = pathlib.Path(self.tmp.name) / "projects"
        (self.home / ".cache/thumbs").mkdir(parents=True)
        (self.home / ".cache/thumbs/a.bin").write_bytes(b"x" * 5_000_000)
        (self.home / ".cache/pip").mkdir()
        (self.home / ".cache/pip/b").write_bytes(b"x" * 1_100_000)
        old = self.root / "oldprj"
        (old / "node_modules/pkg").mkdir(parents=True)
        (old / "node_modules/pkg/i.js").write_bytes(b"x" * 1_200_000)
        (old / "main.js").write_text("x")
        past = time.time() - 90 * 86400
        for p in [old / "main.js", old / "node_modules/pkg/i.js", old / "node_modules/pkg", old / "node_modules", old]:
            os.utime(p, (past, past))
        new = self.root / "newprj"
        (new / ".venv").mkdir(parents=True)
        (new / "app.py").write_text("x")
        (self.home / ".local/share/Trash/files").mkdir(parents=True)
        (self.home / ".local/share/Trash/files/junk").write_bytes(b"x" * 700_000)
        (self.home / ".local/share/Trash/info").mkdir()
        (self.home / "secret").mkdir()
        (self.home / ".cache/escape").symlink_to(self.home / "secret")

    def tearDown(self):
        self.tmp.cleanup()

    def run_tool(self, *args):
        env = {"HOME": str(self.home), "XDG_CACHE_HOME": str(self.home / ".cache"), "PATH": self.path,
               "OS_RISE_PROJECT_ROOTS": str(self.root)}
        r = subprocess.run([sys.executable, str(SCRIPT), *args], capture_output=True, text=True, env=env, timeout=60)
        return r, (json.loads(r.stdout.strip().splitlines()[-1]) if r.stdout.strip() else None)   # the scan prints as it goes: the last line has it all

    def test_scan_lists_caches_inactive_builds_and_trash(self):
        r, out = self.run_tool("scan")
        self.assertEqual(r.returncode, 0, r.stderr)
        cats = {c["id"]: c for c in out["categories"]}
        cache = {i["label"]: i for i in cats["cache"]["items"]}
        self.assertGreaterEqual(cache["thumbs"]["bytes"], 5_000_000)
        self.assertEqual(cache["thumbs"]["action"], "cache:thumbs")
        builds = [i["path"] for i in cats["builds"]["items"]]
        self.assertEqual(builds, [str(self.root / "oldprj/node_modules")])     # newprj is active: not offered
        self.assertGreaterEqual(cats["trash"]["bytes"], 700_000)
        self.assertNotIn("escape", cache)                                     # symlinks are not caches

    def builds(self):
        r, out = self.run_tool("scan")
        self.assertEqual(r.returncode, 0, r.stderr)
        return sorted(str(pathlib.Path(i["path"]).relative_to(self.root)) for c in out["categories"] if c["id"] == "builds" for i in c["items"])

    def age(self, folder):
        past = time.time() - 90 * 86400
        for d, _, files in os.walk(folder):
            for p in [d, *(os.path.join(d, f) for f in files)]:
                os.utime(p, (past, past), follow_symlinks=False)

    def fill(self, path, *beside):
        """A folder of 1.2 MB, with marker files next to or inside it."""
        path.mkdir(parents=True)
        (path / "data").write_bytes(b"x" * 1_200_000)
        for f in beside:
            (path / f).write_text("x")

    def test_work_deep_inside_keeps_a_project_active(self):
        deep = self.root / "oldprj/src/main/java/com/me/app/New.java"
        deep.parent.mkdir(parents=True)
        self.age(self.root / "oldprj")
        self.assertEqual(self.builds(), ["oldprj/node_modules"])
        deep.write_text("typed today")
        self.assertEqual(self.builds(), [])
        r, out = self.run_tool("clean", "build:" + str(self.root / "oldprj/node_modules"), "--yes")   # also when the list on screen is older
        self.assertIn("error", out)
        self.assertTrue((self.root / "oldprj/node_modules/pkg/i.js").exists())

    def test_only_real_build_folders_are_offered(self):
        prj = self.root / "oldprj"
        self.fill(prj / "src/target")                       # hand-written, only the name is the same
        self.fill(prj / "venv")
        self.fill(prj / "rust/target", "CACHEDIR.TAG")
        self.fill(prj / "java/target")
        (prj / "java/pom.xml").write_text("x")
        self.fill(prj / "py/.venv", "pyvenv.cfg")
        self.age(prj)
        self.assertEqual(self.builds(), ["oldprj/java/target", "oldprj/node_modules", "oldprj/py/.venv", "oldprj/rust/target"])
        for wrong in ("src/target", "venv"):
            r, out = self.run_tool("clean", f"build:{prj / wrong}", "--yes")
            self.assertIn("error", out, wrong)
            self.assertTrue((prj / wrong / "data").exists())

    @unittest.skipUnless(shutil.which("git"), "needs git")
    def test_files_kept_in_git_are_never_offered(self):
        prj = self.root / "oldprj"
        self.fill(prj / "web/node_modules")
        git = ["git", "-C", str(prj), "-c", "user.name=t", "-c", "user.email=t@t"]
        subprocess.run([*git, "init", "-q"], check=True)
        subprocess.run([*git, "add", "main.js", "node_modules/pkg/i.js"], check=True)
        self.age(prj)
        self.assertEqual(self.builds(), [])                 # git is there but can't be asked (PATH is empty): keep everything
        self.path = os.path.dirname(shutil.which("git"))
        self.assertEqual(self.builds(), ["oldprj/web/node_modules"])
        r, out = self.run_tool("clean", "build:" + str(prj / "node_modules"), "--yes")
        self.assertIn("error", out)
        self.assertTrue((prj / "node_modules/pkg/i.js").exists())

    def test_one_broken_part_does_not_stop_the_scan(self):
        for name in ("a.zip", "b.zip"):
            (self.home / "Downloads").mkdir(exist_ok=True)
            (self.home / "Downloads" / name).write_bytes(b"x" * 10)
        m = load(self.home)
        real = pathlib.Path.is_file

        def renamed_meanwhile(p, **k):
            there = real(p, **k)
            if p.name == "a.zip" and there:
                os.unlink(p)
            return there
        with mock.patch.object(pathlib.Path, "is_file", renamed_meanwhile):
            self.assertEqual([i["label"] for i in m.scan_downloads()["items"]], ["b.zip"])
        with mock.patch.object(m, "scan_nix", side_effect=RuntimeError("boom")), contextlib.redirect_stdout(io.StringIO()) as text:
            m.scan()
        last = json.loads(text.getvalue().splitlines()[-1])
        self.assertTrue(last["done"])
        self.assertEqual(len(last["categories"]), 8)
        self.assertEqual([c["id"] for c in last["categories"] if c.get("error")], ["nix"])

    def test_drive_names_with_spaces_and_accents(self):
        m = load(self.home)
        for raw, name in (("/mnt/my\\040disk", "/mnt/my disk"), ("/mnt/Música", "/mnt/Música"), ("/mnt/a\\134b\\011c", "/mnt/a\\b\tc"), ("/mnt/படம்", "/mnt/படம்")):
            self.assertEqual(m.plain(raw), name)

    def test_dry_run_frees_nothing(self):
        r, out = self.run_tool("clean", "cache:thumbs")
        self.assertTrue(out["dryRun"])
        self.assertGreaterEqual(out["bytes"], 5_000_000)
        self.assertTrue((self.home / ".cache/thumbs/a.bin").exists())

    def test_clean_cache_with_yes(self):
        r, out = self.run_tool("clean", "cache:thumbs", "--yes")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertFalse((self.home / ".cache/thumbs").exists())
        self.assertTrue((self.home / ".cache/pip/b").exists())

    def test_refuses_escapes(self):
        for target in ["cache:../secret", "cache:escape", "cache:", "build:" + str(self.home / "secret"),
                       "build:" + str(self.root / "newprj/app.py"), "trash-file:/etc/passwd", "rm:/"]:
            r, out = self.run_tool("clean", target, "--yes")
            self.assertNotEqual(r.returncode, 0, target)
            self.assertIn("error", out, target)
        self.assertTrue((self.home / "secret").exists())

    def test_clean_build_and_trash(self):
        r, out = self.run_tool("clean", "build:" + str(self.root / "oldprj/node_modules"), "--yes")
        self.assertEqual(r.returncode, 0, r.stderr + r.stdout)
        self.assertFalse((self.root / "oldprj/node_modules").exists())
        self.assertTrue((self.root / "oldprj/main.js").exists())
        r, out = self.run_tool("clean", "trash-empty", "--yes")
        self.assertEqual(list((self.home / ".local/share/Trash/files").iterdir()), [])

    def test_clear_all_spares_what_is_kept_or_in_use(self):
        for name in ("cliphist", "busyapp"):
            (self.home / ".cache" / name).mkdir()
            (self.home / ".cache" / name / "db").write_bytes(b"x" * 1_900_000)
        with open(self.home / ".cache/busyapp/db"):
            r, out = self.run_tool("scan")
            every = next(c for c in out["categories"] if c["id"] == "cache")["all"]
            self.assertGreaterEqual(every["bytes"], 6_100_000)
            self.assertLess(every["bytes"], 7_000_000)
            r, out = self.run_tool("clean", "cache:busyapp", "--yes")
            self.assertIn("in use", out["error"])
            r, out = self.run_tool("clean", "cache-all", "--yes")
            self.assertEqual(r.returncode, 0, r.stderr + r.stdout)
        left = sorted(p.name for p in (self.home / ".cache").iterdir())
        self.assertEqual(left, ["busyapp", "cliphist", "escape"])
        self.assertTrue((self.home / "secret").exists())

    def test_measure_is_remembered(self):
        big = self.root / "big/deep"
        big.mkdir(parents=True)
        with open(big / "film.mkv", "wb") as f:
            os.posix_fallocate(f.fileno(), 0, 25_000_000)
        env = {"HOME": str(self.home), "XDG_CACHE_HOME": str(self.home / ".cache"), "PATH": os.environ["PATH"]}
        def tool(*a):
            return json.loads(subprocess.run([sys.executable, str(SCRIPT), *a], capture_output=True, text=True, env=env, timeout=60).stdout)
        self.assertEqual(tool("tree", str(self.root))["rows"], [])
        now = tool("measure", str(self.root))
        self.assertEqual([(pathlib.Path(p).name, d) for p, n, d in now["rows"]][-1], ("film.mkv", False))
        self.assertEqual(len(now["rows"]), 3)
        self.assertEqual(tool("tree", str(self.root)), now)
        self.assertIn("error", tool("measure", str(self.root / "nothing")))

    def test_drives_lists_partitions(self):
        r = subprocess.run([sys.executable, str(SCRIPT), "drives"], capture_output=True, text=True, timeout=60)
        for d in json.loads(r.stdout)["drives"]:
            self.assertTrue(d["name"] and d["state"] in ("open", "swap", "closed"), d)

    def test_no_trash_of_a_drive_that_is_not_there(self):
        for a in ("trash:/nowhere", "bin:" + str(self.home), "trash:/../etc"):
            r, out = self.run_tool("clean", a, "--yes")
            self.assertIn("error", out, a)

    def test_nix_gc_goes_to_a_terminal(self):
        r, out = self.run_tool("clean", "nix-gc:5", "--yes")
        self.assertEqual(r.returncode, 0)
        self.assertIn("--delete-generations +5", out["terminal"])
        self.assertIn("nix-collect-garbage", out["terminal"])
        r, out = self.run_tool("clean", "nix-gc:zero", "--yes")
        self.assertNotEqual(r.returncode, 0)


if __name__ == "__main__":
    unittest.main()
