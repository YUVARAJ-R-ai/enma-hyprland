"""tools/update with pretend repos in a temporary folder."""
import importlib.machinery
import importlib.util
import json
import pathlib
import subprocess
import tempfile
import unittest
from unittest import mock

TOOL = pathlib.Path(__file__).resolve().parents[1] / "update"
loader = importlib.machinery.SourceFileLoader("os_rise_update", str(TOOL))
up = importlib.util.module_from_spec(importlib.util.spec_from_loader("os_rise_update", loader))
loader.exec_module(up)


class Update(unittest.TestCase):
    def setUp(self):
        t = tempfile.TemporaryDirectory()
        self.addCleanup(t.cleanup)
        t = pathlib.Path(t.name)
        who = {"GIT_AUTHOR_NAME": "t", "GIT_AUTHOR_EMAIL": "t@t", "GIT_COMMITTER_NAME": "t", "GIT_COMMITTER_EMAIL": "t@t", "GIT_CONFIG_GLOBAL": "/dev/null"}
        p = mock.patch.dict("os.environ", who)
        p.start()
        self.addCleanup(p.stop)
        self.part, self.os, self.hub = t / "lock", t / "os", t / "hub"
        for d in (self.part, self.os):
            subprocess.run(["git", "init", "-q", "-b", "main", str(d)], check=True)
        subprocess.run(["git", "init", "-q", "--bare", str(self.hub)], check=True)
        self.publish("one")
        (self.os / "parts.json").write_text(json.dumps({"lock": {"url": f"file://{self.part}", "rev": "", "hash": "", "files": {"gate": "shell/gate"}}}))
        self.commit(self.os)
        up.git(self.os, "remote", "add", "origin", str(self.hub))

    def commit(self, d):
        up.git(d, "add", "-A")
        up.git(d, "commit", "-q", "-m", "x")

    def publish(self, text):
        (self.part / "gate").mkdir(exist_ok=True)
        (self.part / "gate/a.qml").write_text(text)
        self.commit(self.part)

    def has(self):
        return (self.os / "shell/gate/a.qml").read_text()

    def test_takes_tests_and_publishes(self):
        up.update(self.os, [], lambda: True, True)
        self.assertEqual(self.has(), "one")
        self.assertEqual(up.git(self.hub, "rev-parse", "stable"), up.git(self.os, "rev-parse", "HEAD"))
        self.assertEqual(up.parts.edited(self.os), [])

    def test_a_bad_version_changes_nothing(self):
        up.update(self.os, [], lambda: True, True)
        good = up.git(self.hub, "rev-parse", "stable")
        self.publish("broken")
        with self.assertRaises(SystemExit):
            up.update(self.os, [], lambda: self.has() != "broken", True)
        self.assertEqual((self.has(), up.git(self.hub, "rev-parse", "stable"), up.git(self.os, "status", "--porcelain")), ("one", good, ""))

    def test_a_change_inside_os_rise_is_noticed(self):
        up.update(self.os, [], lambda: True, False)
        (self.os / "shell/gate/a.qml").write_text("here")
        self.assertIn("projects/lock", up.parts.edited(self.os)[0])
        with self.assertRaises(SystemExit):   # not committed: nothing of the owner's is thrown away
            up.update(self.os, [], lambda: True, False)
        self.assertEqual(self.has(), "here")


if __name__ == "__main__":
    unittest.main()
