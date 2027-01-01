import importlib.machinery
import importlib.util
import json
import os
import tempfile
import threading
import unittest
from http.server import BaseHTTPRequestHandler
from pathlib import Path
from socketserver import ThreadingUnixStreamServer
from unittest import mock

loader = importlib.machinery.SourceFileLoader("ask", str(Path(__file__).parents[1] / "ask"))
ask = importlib.util.module_from_spec(importlib.util.spec_from_loader("ask", loader))
loader.exec_module(ask)


def words(t): return [{"content": t}]
def call(name, /, **a):   # in two pieces, as the real engine sends it
    raw = json.dumps(a)
    return [{"tool_calls": [{"index": 0, "id": "c1", "function": {"name": name, "arguments": raw[:4]}}]}, {"tool_calls": [{"index": 0, "function": {"arguments": raw[4:]}}]}]


class Asking(unittest.TestCase):
    """The whole loop against a stand-in model on a socket file."""
    def setUp(self):
        d = tempfile.TemporaryDirectory(); self.addCleanup(d.cleanup)
        self.dir, self.asked, self.turns = Path(d.name, "work"), [], []
        self.dir.mkdir()
        test = self

        class Model(BaseHTTPRequestHandler):
            def address_string(self): return ""
            def log_message(self, *a): pass
            def do_GET(self): self.send_response(200); self.end_headers()
            def do_POST(self):
                test.asked.append(json.loads(self.rfile.read(int(self.headers["Content-Length"]))))
                self.send_response(200); self.end_headers()
                for delta in test.turns.pop(0):
                    self.wfile.write(b"data: " + json.dumps({"choices": [{"delta": delta}]}).encode() + b"\n\n")
                self.wfile.write(b"data: [DONE]\n\n")
        sock = str(Path(d.name, "s"))
        server = ThreadingUnixStreamServer(sock, Model); server.daemon_threads = True
        threading.Thread(target=server.serve_forever, daemon=True).start()
        self.addCleanup(server.server_close); self.addCleanup(server.shutdown)
        for p in (mock.patch.object(ask, "cockpit", lambda what: {"sock": sock, "trouble": ""}), mock.patch.object(ask, "note", lambda *a, **k: None)):
            p.start(); self.addCleanup(p.stop)
        old = os.getcwd(); os.chdir(self.dir); self.addCleanup(os.chdir, old)

    def go(self, *turns):
        self.turns, said = list(turns), []
        messages = [{"role": "system", "content": "s"}, {"role": "user", "content": "q"}]
        ask.answer(messages, said.append)
        return "".join(said), [m["content"] for m in messages if m["role"] == "tool"]

    def test_reads_a_file_and_answers(self):
        Path("a.txt").write_text("the port is 4100\n")
        said, results = self.go(call("read_file", path="a.txt"), words("It is 4100"))
        self.assertEqual(said, "It is 4100")
        self.assertEqual(results, ["the port is 4100\n"])
        self.assertEqual(self.asked[1]["messages"][-1]["content"], "the port is 4100\n")   # the model got it

    def test_a_command_runs_only_after_yes(self):
        with mock.patch.object(ask, "agreed", lambda c: False):
            _, no = self.go(call("run", command="touch made"), words("It printed 42"))
        self.assertFalse(Path("made").exists()); self.assertEqual((no, len(self.asked)), (["Not run."], 1))   # and it cannot make up a result
        shown = []
        with mock.patch.object(ask, "agreed", lambda c: shown.append(c) or True):
            _, yes = self.go(call("run", command="touch made; echo hi; \x1b(exit 3)"), words("ok"))
        self.assertTrue(Path("made").exists()); self.assertEqual(yes, ["hi\n\n[exit code 3]"])
        self.assertEqual(shown, ["touch made; echo hi; (exit 3)"])   # nothing hidden from the person

    def test_stops_going_round(self):
        said, results = self.go(*[call("list_files")] * ask.STEPS, words("done"))
        self.assertEqual(said, "done"); self.assertIn("already did", results[1])
        self.assertNotIn("tools", self.asked[-1])

    def test_a_broken_call_is_told_to_the_model(self):
        _, results = self.go([{"tool_calls": [{"index": 0, "function": {"name": "read_file", "arguments": "{nope"}}]}], words("sorry"))
        self.assertIn("did not work", results[0])


class Files(unittest.TestCase):
    def setUp(self):
        d = tempfile.TemporaryDirectory(); self.addCleanup(d.cleanup)
        Path(d.name, "out.txt").write_text("outside")
        work = Path(d.name, "work"); work.mkdir()
        old = os.getcwd(); os.chdir(work); self.addCleanup(os.chdir, old)
        Path(".env").write_text("TOKEN=abc"); Path("a.py").write_text("token = 1\n"); os.symlink("../out.txt", "link")
        p = mock.patch.object(ask, "note", lambda *a, **k: None); p.start(); self.addCleanup(p.stop)

    def use(self, name, /, **a): return ask.use(name, json.dumps(a))

    def test_stays_in_the_folder_and_away_from_keys(self):
        for path in ("../out.txt", "link", "/etc/passwd", "~"):
            self.assertIn("outside", self.use("read_file", path=path), path)
        self.assertIn("stays closed", self.use("read_file", path=".env"))
        self.assertNotIn("abc", self.use("search", text="token|abc", path=".") + self.use("list_files", name=".env"))
        self.assertIn("a.py", self.use("search", text="token"))
        self.assertIn("No such file", self.use("search", text="x", path="--pre=sh"))   # a name, never an option
        self.assertNotIn("outside", self.use("search", text="--follow"))

    def test_git_leaves_keys_out(self):
        for a in (["init", "-q"], ["add", "-f", "."], ["-c", "user.name=t", "-c", "user.email=t@t", "commit", "-qm", "first"]):
            ask.subprocess.run(["git", *a], check=True)
        Path(".env").write_text("TOKEN=new"); Path("a.py").write_text("token = 2\n")
        text = self.use("git_info")
        self.assertIn("token = 2", text); self.assertNotIn("TOKEN=new", text)

    def test_long_files_come_in_parts(self):
        Path("long").write_text("".join(f"line {i}\n" for i in range(1, 2000)))
        first = self.use("read_file", path="long")
        at = int(first.rsplit("line ", 1)[1].rstrip("]"))
        self.assertTrue(self.use("read_file", path="long", line=at).startswith(f"line {at}\n"))


class Fit(unittest.TestCase):
    def test_keeps_the_rules_and_the_last_question(self):
        m = [{"role": "system", "content": "rules"}]
        for i in range(6):
            m += [{"role": "user", "content": f"q{i}"}, {"role": "tool", "content": "x" * 4000}, {"role": "assistant", "content": "y" * 3000}]
        m.append({"role": "user", "content": "last"})
        ask.fit(m)
        self.assertLessEqual(sum(len(json.dumps(x)) for x in m), ask.ROOM)
        self.assertEqual((m[0]["content"], m[1]["role"], m[-1]["content"]), ("rules", "user", "last"))


if __name__ == "__main__":
    unittest.main()
