import importlib.util
import os
import subprocess
import tempfile
import unittest
from pathlib import Path

spec = importlib.util.spec_from_file_location("around", Path(__file__).parents[2] / "shell/services/copilot/around.py")
around = importlib.util.module_from_spec(spec)
spec.loader.exec_module(around)


class Git(unittest.TestCase):
    def test_describes_changes_and_stays_small(self):
        with tempfile.TemporaryDirectory() as d:
            env = dict(os.environ, HOME=d, GIT_CONFIG_NOSYSTEM="1")
            def git(*a): subprocess.run(["git", "-C", d, "-c", "user.name=t", "-c", "user.email=t@t", *a], check=True, capture_output=True, env=env)
            self.assertIn("not a git repository", around.git(d))
            git("init", "-q")
            Path(d, "a").write_text("one\n")
            git("add", "a"); git("commit", "-qm", "first")
            Path(d, "a").write_text("two\n" + "long line\n" * 5000)
            text = around.git(d)
            self.assertIn("first", text); self.assertIn("Unstaged changes", text); self.assertIn("+two", text)
            self.assertLess(len(text), around.ROOM + 200)
            git("add", "a"); Path(d, "a").write_text("three\n")
            self.assertIn("Staged changes", around.git(d))   # the commit message is about what will be committed


if __name__ == "__main__":
    unittest.main()
