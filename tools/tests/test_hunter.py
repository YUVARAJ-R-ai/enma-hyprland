"""The Hunter connection against the pretend server (fake_hunter.py, a copy of docs/fake_hunter.py in the Hunter project)."""
import contextlib
import datetime as dt
import importlib.util
import io
import json
import os
import pathlib
import socket
import stat
import subprocess
import sys
import tempfile
import threading
import unittest
from unittest import mock

HERE = pathlib.Path(__file__).resolve().parent
SCRIPT = HERE.parents[1] / "shell/services/hunter/hunter.py"


def load(path):
    spec = importlib.util.spec_from_file_location(path.stem, path)
    m = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(m)
    return m


fake = load(HERE / "fake_hunter.py")


class HunterTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.home = pathlib.Path(self.tmp.name)
        self.server = fake.Server("normal", dt.date.today(), 0.2)
        handler = fake.handler(self.server)
        self.calls = calls = []

        class Quiet(handler):
            def handle_call(self):
                calls.append((self.command, self.path, dict(self.headers)))
                handler.handle_call(self)
            do_GET = do_PUT = do_POST = handle_call

            def log_message(self, *a):
                pass
        self.http = fake.ThreadingHTTPServer(("127.0.0.1", 0), Quiet)
        threading.Thread(target=self.http.serve_forever, kwargs={"poll_interval": 0.02}, daemon=True).start()
        self.addCleanup(self.http.server_close)
        self.addCleanup(self.http.shutdown)
        self.url = f"http://127.0.0.1:{self.http.server_port}"
        env = {"HOME": str(self.home), "XDG_CONFIG_HOME": str(self.home / "config"), "XDG_CACHE_HOME": str(self.home / "cache"), "XDG_STATE_HOME": str(self.home / "state")}
        self.env = {**env, "PATH": os.environ["PATH"]}
        with mock.patch.dict(os.environ, env):
            self.h = load(SCRIPT)
        self.h.WAITS = (0, 0)
        self.clock = dt.datetime.now().astimezone().replace(hour=12, minute=0)
        self.h.now = lambda: self.clock
        self.config = self.home / "config/os-rise"

    # -- helpers
    def connect(self, read="hk_fake_read", write="hk_fake_write", url=None):
        with contextlib.redirect_stdout(io.StringIO()) as text:
            ok = self.h.connect([url or self.url, read, write])
        return ok, text.getvalue()

    def run_tool(self, *args):
        with contextlib.redirect_stdout(io.StringIO()) as text:
            self.h.main(["--workouts", *args])
        return json.loads(text.getvalue())

    def sync(self, *flags):
        return self.run_tool(*flags, "sync")

    def later(self, **delta):
        self.clock += dt.timedelta(**delta)

    def writes(self):
        return [(m, p) for m, p, _ in self.calls if m != "GET"]

    def quest(self, state, title):
        return next(q for q in state["parts"]["quests"]["v"]["today"] if q["title"] == title)

    # -- connecting
    def test_connect_keeps_the_keys_private(self):
        ok, text = self.connect()
        self.assertTrue(ok, text)
        for name in ("hunter-read", "hunter-write", "hunter-address"):
            self.assertEqual(stat.S_IMODE(os.stat(self.config / name).st_mode), 0o600)
        self.assertEqual(stat.S_IMODE(os.stat(self.config).st_mode), 0o700)
        self.assertEqual((self.config / "hunter-read").read_text(), "Authorization: Bearer hk_fake_read\n")
        self.assertNotIn("hk_", text)

    def test_connect_refuses_wrong_keys_and_addresses(self):
        for read, write, url, word in (("hk_fake_write", "", None, "only read"), ("hk_fake_read", "hk_fake_read", None, "may not add"), ("hk_nobody", "", None, "no longer works"),
                                       ("hello", "", None, "hk_"), ("hk_fake_read", "", "http://hunter.example", "https://"), ("hk_fake_read", "", "ftp://127.0.0.1", "https://"),
                                       ("hk_fake_read", "", "http://127.0.0.1.evil.example", "https://"), ("hk_fake_read", "", "https://me@evil.example", "https://")):
            ok, text = self.connect(read, write, url)
            self.assertFalse(ok, (read, write, url))
            self.assertIn(word, text)
            self.assertFalse((self.config / "hunter-read").exists())
        self.server.scopes = lambda key: ["quests:write", "workouts:write"] if key == "hk_fake_write" else fake.READ
        self.assertIn("workouts", self.connect()[1])

    def test_connect_with_an_older_or_newer_server(self):
        self.server.switch("older-server")
        self.assertIn("Hunter needs an update", self.connect()[1])
        self.server.switch("newer-field")
        self.assertTrue(self.connect()[0])

    def test_connect_waits_for_a_sleeping_server(self):
        self.server.switch("waking")
        ok, text = self.connect()
        self.assertTrue(ok, text)
        self.assertIn("Waking Hunter up", text)

    def test_nothing_connected_asks_nobody(self):
        s = self.sync()
        self.assertFalse(s["connected"])
        self.assertEqual(self.calls, [])

    def test_a_key_others_can_read_is_refused(self):
        self.connect()
        self.calls.clear()
        os.chmod(self.config / "hunter-read", 0o644)
        self.assertIn("private", self.sync()["note"])
        self.assertNotIn("hk_fake_read", json.dumps(self.calls))

    def test_never_follows_a_redirect(self):
        self.connect()
        seen = []

        def move(handler_self, status, body, headers=None):
            seen.append(handler_self.path)
            handler_self.send_response(302)
            handler_self.send_header("Location", self.url + "/elsewhere")
            handler_self.send_header("Content-Length", "0")
            handler_self.end_headers()
        with mock.patch.object(self.http.RequestHandlerClass, "send", move):
            s = self.sync()
        self.assertNotIn("/elsewhere", seen)
        self.assertIn("address", s["note"])

    # -- reading
    def test_reads_the_whole_day(self):
        self.connect()
        s = self.sync("--money")
        self.assertTrue(s["connected"] and s["canQuest"] and s["canMoney"])
        self.assertEqual((s["parts"]["hunter"]["v"]["level"], s["parts"]["hunter"]["v"]["rank"]), (7, "E"))
        self.assertEqual(len(s["parts"]["quests"]["v"]["today"]), 4)
        self.assertEqual(s["parts"]["finance"]["v"]["spent_today"], 18000)
        self.assertEqual((s["note"], s["events"]), ("", []))          # the first answer tells nothing
        self.assertEqual(stat.S_IMODE(os.stat(self.h.COPY).st_mode), 0o600)
        self.assertNotIn("hk_", self.h.COPY.read_text() + json.dumps(s))

    def test_money_is_off_unless_asked_for(self):
        self.connect()
        self.sync("--money")
        self.assertIn("spent_today", self.h.COPY.read_text())
        s = self.sync()
        self.assertNotIn("finance", s["parts"])
        self.assertFalse(s["canMoney"])
        self.assertNotIn("spent_today", self.h.COPY.read_text())      # and gone from the saved copy
        self.assertIn("finance", self.sync("--money")["parts"])       # the "nothing changed" answer must not hide it

    def test_switching_money_off_works_offline(self):
        self.connect()
        self.sync("--money")
        self.server.switch("offline")
        self.sync()
        self.assertNotIn("spent_today", self.h.COPY.read_text())

    def test_nothing_changed_is_a_small_answer(self):
        self.connect()
        self.sync()
        self.later(minutes=20)
        s = self.sync()
        self.assertIn("If-None-Match", self.calls[-1][2])
        self.assertEqual(s["parts"]["quests"]["at"], int(self.clock.timestamp() * 1000))
        self.assertEqual(len(s["parts"]["quests"]["v"]["today"]), 4)

    def test_a_part_that_fails_keeps_its_last_values(self):
        self.connect()
        first = self.sync("--money")
        self.server.switch("money-fails")
        self.later(minutes=20)
        s = self.sync("--money")
        self.assertEqual(s["parts"]["finance"], first["parts"]["finance"])
        self.assertGreater(s["parts"]["quests"]["at"], first["parts"]["quests"]["at"])
        self.assertEqual(s["events"], [])
        self.server.switch("no-permission")                           # not allowed any more: gone, not old
        s = self.sync("--money")
        self.assertEqual(sorted(s["parts"]), ["hunter"])

    def test_reading_troubles(self):
        self.connect()
        self.sync()
        for situation, again, word in (("offline", -1, "Waking"), ("server-error", -1, "problem"), ("broken-json", -1, "Waking"), ("older-server", 0, "Hunter needs an update"),
                                       ("newer-field", 0, ""), ("wrong-key", 0, "no longer works")):
            self.server.switch(situation)
            s = self.sync(*(["--month-start=2"] if situation == "broken-json" else []))   # else "nothing changed", which has no body to break
            self.assertEqual(s["again"], again, situation)
            self.assertIn(word, s["note"], situation)
            self.assertEqual(s["parts"]["hunter"]["v"]["level"], 7, situation)     # the old data stays
        self.assertTrue(s["connected"])

    def test_a_dead_key_is_not_tried_again_and_a_new_one_is(self):
        self.connect()
        self.server.switch("wrong-key")
        self.sync()
        self.calls.clear()
        self.assertIn("no longer works", self.sync()["note"])
        self.assertEqual(self.calls, [])
        self.server.switch("normal")
        self.connect()
        self.assertEqual(self.sync()["note"], "")

    def test_an_expired_key_says_so_and_warns_before(self):
        self.connect()
        self.server.expires = (self.clock + dt.timedelta(days=7, hours=1)).astimezone(dt.timezone.utc).isoformat().replace("+00:00", "Z")
        self.assertEqual(self.sync()["note"], "")
        self.later(days=1)
        with mock.patch.object(fake, "not_future", lambda v, what="on": fake.a_day(v, what)):
            self.assertIn("stops working", self.sync()["note"])
            self.later(days=7)
            self.server.switch("expired-key")
            self.assertIn("expired", self.sync()["note"])

    def test_too_many_waits_as_told(self):
        self.connect()
        self.sync()
        self.server.switch("too-many")
        s = self.sync()
        self.assertTrue(1 <= s["again"] <= 7, s["again"])
        self.assertEqual(s["note"], "")
        self.calls.clear()
        self.sync()
        self.assertEqual(self.calls, [])

    def test_wrong_clock_is_said(self):
        self.connect()
        self.sync()
        self.later(days=4)
        self.assertIn("clock", self.sync()["note"])

    # -- writing
    def test_done_is_saved_first_and_sent_later(self):
        self.connect()
        s = self.sync()
        q = self.quest(s, "Read 20 pages")
        self.server.switch("offline")
        s = self.run_tool("done", q["id"])
        self.assertEqual([(e["kind"], e["quest"], e["state"]) for e in s["queue"]], [("done", q["id"], "waiting")])
        self.assertEqual(stat.S_IMODE(os.stat(self.h.QUEUE).st_mode), 0o600)
        self.assertEqual(len(self.run_tool("done", q["id"])["queue"]), 1)     # a second press changes nothing
        s = self.sync()
        self.assertEqual((len(s["queue"]), s["again"]), (1, -1))
        made = json.loads(self.h.QUEUE.read_text())[0]["body"]["on"]
        self.assertEqual(made, str(self.clock.date()))
        self.server.switch("normal")
        s = self.sync()
        self.assertEqual(s["queue"], [])
        self.assertTrue(self.quest(s, "Read 20 pages")["reported_at"])
        self.assertEqual([e["kind"] for e in s["events"]], ["waiting"])

    def test_the_day_is_the_day_of_the_press(self):
        self.connect()
        s = self.sync()
        self.clock = self.clock.replace(hour=23, minute=59) - dt.timedelta(days=1)
        self.run_tool("done", self.quest(s, "Read 20 pages")["id"])
        self.later(minutes=6)
        bodies = []
        with mock.patch.object(self.server, "report", lambda row, body: bodies.append(body) or {"applied": True}):
            self.sync()
        self.assertEqual(bodies[0]["on"], str((self.clock - dt.timedelta(days=1)).date()))

    def test_a_lost_answer_never_doubles(self):
        for situation in ("lost-answer", "broken-json"):
            self.server.switch("reset")
            self.connect()
            self.sync("--money")
            self.server.switch(situation)
            self.run_tool("--money", "add", "Call home")
            self.run_tool("--money", "spend", "45.50 Tea")
            for _ in range(3):
                self.sync("--money")
            self.server.switch("normal")
            s = self.sync("--money")
            self.assertEqual(s["queue"], [], situation)
            self.assertEqual(sum(q["title"] == "Call home" for q in self.server.day.quests), 1, situation)
            self.assertEqual([m["own"] for m in self.server.day.money[2:]], [4550], situation)

    def test_every_add_only_adds(self):
        self.connect()
        self.run_tool("add", "Call home")
        self.run_tool("--money", "spend", "45 Tea")
        self.sync("--money")
        puts = [h for m, _, h in self.calls if m == "PUT"]
        self.assertEqual([h["If-None-Match"] for h in puts], ["*", "*"])
        self.assertEqual({h["Authorization"] for h in puts}, {"Bearer hk_fake_write"})
        self.assertEqual({h["Authorization"] for m, p, h in self.calls if p.startswith("/v1/today")}, {"Bearer hk_fake_read"})

    def test_expense_amounts_are_exact(self):
        for text, paise, note in (("45.50 Tea", 4550, "Tea"), ("₹1,200.5 train to X", 120050, "train to X"), ("0.07 x", 7, "x"), ("19.99", 1999, ""), ("8 2 cakes", 800, "2 cakes")):
            self.assertEqual(self.h.expense(text), (paise, note))
        for text in ("", "Tea", "0 Tea", "0.00", "1.234 x", "-5 x", "12abc", "1e3 x", "9" * 14):
            with self.assertRaises(self.h.Bad, msg=text):
                self.h.expense(text)

    def test_bad_input_is_not_saved(self):
        self.connect()
        self.sync()
        for args in (("add", "  "), ("add", "x" * 501), ("done", "../key"), ("done", ""), ("spend", "5 tea")):   # spend: money is off
            s = self.run_tool(*args)
            self.assertTrue(s["note"], args)
            self.assertEqual(s["queue"], [])

    def test_without_a_writing_key_nothing_is_kept(self):
        self.connect(write="")
        s = self.sync()
        self.assertFalse(s["canQuest"])
        for args in (("add", "Call home"), ("done", self.quest(s, "Read 20 pages")["id"])):
            s = self.run_tool(*args)
            self.assertFalse(s["ok"])
            self.assertEqual(s["queue"], [])

    def test_refused_work_is_set_aside_not_lost(self):
        self.connect()
        self.server.switch("empty")
        self.run_tool("--money", "spend", "45 Tea")
        self.run_tool("add", "Call home")
        s = self.sync("--money")
        self.assertEqual([(e["state"], e["text"]) for e in s["queue"]], [("aside", "₹45.00 Tea")])     # and the quest behind it went through
        self.assertIn("account", s["queue"][0]["why"])
        n = s["queue"][0]["n"]
        self.calls.clear()
        self.sync("--money")
        self.assertEqual(self.writes(), [])
        self.assertEqual(self.run_tool("again", n)["queue"][0]["state"], "waiting")
        self.assertEqual(self.run_tool("drop", n)["queue"], [])

    def test_no_permission_to_add(self):
        self.connect()
        self.server.switch("no-permission")
        self.run_tool("--money", "spend", "45 Tea")
        self.assertIn("may not", self.sync("--money")["queue"][0]["why"])

    def test_server_errors_do_not_block_the_rest_for_ever(self):
        self.connect()
        self.sync()
        self.run_tool("add", "Breaks the server")
        self.run_tool("add", "Fine")
        real = self.server.add_quest

        def add(row, body, only_add):
            if body["title"] != "Fine":
                raise fake.Refuse(500, "server_error", "boom")
            return real(row, body, only_add)
        with mock.patch.object(self.server, "add_quest", add):
            for _ in range(5):
                s = self.sync()
            self.assertEqual([e["state"] for e in s["queue"]], ["aside", "waiting"])
            self.assertEqual([e["text"] for e in self.sync()["queue"]], ["Breaks the server"])

    def test_gone_deleted_and_taken(self):
        self.connect()
        s = self.sync()
        self.run_tool("done", "00000000-0000-4000-8000-0000000000ff")
        s = self.sync()
        self.assertEqual(s["queue"], [])
        self.assertIn("gone", s["events"][0]["text"])
        self.server.switch("deleted")
        self.run_tool("add", "Call home")
        s = self.sync()
        self.assertEqual((s["queue"], s["events"]), ([], []))
        self.server.switch("normal")
        real, ids = self.server.add_quest, []

        def taken(row, body, only_add):
            ids.append(row)
            if len(ids) == 1:
                raise fake.Refuse(409, "already_exists", "Taken")
            return real(row, body, only_add)
        with mock.patch.object(self.server, "add_quest", taken):
            self.run_tool("add", "Call again")
            self.assertEqual(self.sync()["queue"], [])
        self.assertEqual(len(set(ids)), 2)

    def test_a_dead_writing_key_keeps_the_work(self):
        self.connect()
        self.sync()
        self.run_tool("add", "Call home")
        with mock.patch.dict(fake.KEYS):
            del fake.KEYS["hk_fake_write"]
            s = self.sync()
            self.assertEqual(len(s["queue"]), 1)
            self.assertIn("no longer works", s["note"])
            self.assertEqual(s["parts"]["hunter"]["v"]["level"], 7)
        self.connect()
        self.assertEqual(self.sync()["queue"], [])

    def test_nothing_is_written_to_an_older_server(self):
        self.connect()
        self.server.switch("older-server")
        self.run_tool("add", "Call home")
        self.calls.clear()
        self.assertEqual(len(self.sync()["queue"]), 1)
        self.assertEqual(self.writes(), [])

    def test_old_work_asks_before_it_is_sent(self):
        self.connect()
        self.server.switch("offline")
        self.run_tool("add", "Call home")
        self.server.switch("normal")
        self.server.expires = "2099-01-01T00:00:00.000Z"
        with mock.patch.object(fake, "not_future", lambda v, what="on": fake.a_day(v, what)):
            self.later(days=8)
            s = self.sync()
            self.assertEqual([e["state"] for e in s["queue"]], ["old"])
            self.assertEqual(self.writes(), [])
            self.run_tool("again", s["queue"][0]["n"])
            self.assertEqual(self.sync()["queue"], [])

    def test_reporting_an_unsent_quest(self):
        self.connect()
        self.sync()
        s = self.run_tool("add", "Call home")
        s = self.run_tool("done", s["queue"][0]["quest"])
        self.assertEqual([e["text"] for e in s["queue"]], ["Call home", "Call home"])
        with mock.patch.object(self.server, "add_quest", side_effect=fake.Refuse(422, "invalid", "No")):
            self.assertEqual([e["state"] for e in self.sync()["queue"]], ["aside", "aside"])
        self.run_tool("again", s["queue"][0]["n"])
        self.assertEqual(self.sync()["queue"], [])
        self.assertTrue(next(q for q in self.server.day.quests if q["title"] == "Call home")["reported_at"])

    def test_a_broken_queue_file_is_kept_aside(self):
        self.connect()
        self.h.QUEUE.parent.mkdir(parents=True, exist_ok=True)
        self.h.QUEUE.write_text('[{"half')
        self.assertEqual(len(self.run_tool("add", "Call home")["queue"]), 1)
        self.assertEqual([p.read_text() for p in self.h.QUEUE.parent.glob("hunter-queue.json.broken*")], ['[{"half'])

    def test_two_at_once_give_way(self):
        self.connect()
        with self.h.only_one(self.h.NET, wait=False) as mine:
            self.assertTrue(mine)
            self.calls.clear()
            self.assertTrue(self.sync()["busy"])
            self.assertEqual(self.calls, [])
            self.assertEqual(len(self.run_tool("add", "Call home")["queue"]), 1)     # saving never waits for the network

    # -- messages
    def test_a_finished_quest_is_told_once(self):
        self.server.switch("quest-finishes")
        self.connect()
        self.assertEqual(self.sync()["events"], [])
        s = self.sync()
        self.assertEqual([(e["kind"], e["titles"]) for e in s["events"]], [("finished", ["Water the plants"])])
        self.assertEqual(self.sync()["events"], [])

    def test_level_up_is_told_once(self):
        self.server.switch("level-up")
        self.connect()
        self.sync()
        events = self.sync()["events"]
        self.assertEqual([(e["kind"], e.get("level"), e.get("rank")) for e in events], [("finished", None, None), ("level", 8, "D")])
        self.server.day.level = 7                                                    # XP taken back and earned again
        self.sync()
        self.server.day.level = 8
        self.assertEqual(self.sync()["events"], [])

    def test_streak_and_money_messages(self):
        self.connect()
        self.sync("--money")
        self.clock = self.clock.replace(hour=18, minute=5)
        self.server.switch("offline")                                                # also from today's saved copy
        self.assertEqual([e["kind"] for e in self.sync("--money")["events"]], ["streak"])
        self.assertEqual(self.sync("--money")["events"], [])
        self.server.switch("normal")
        self.server.day.last_seen = dt.date.today() - dt.timedelta(days=3)
        self.server.day.money.append({"on": dt.date.today(), "own": 100, "reviewed": False})
        self.assertEqual([e["kind"] for e in self.sync("--money")["events"]], ["broken", "money"])
        self.assertEqual(self.sync("--money")["events"], [])

    def test_a_part_switched_on_later_starts_quietly(self):
        self.connect()
        self.sync()
        self.assertEqual(self.sync("--money")["events"], [])

    # -- leaving
    def test_disconnect_leaves_nothing(self):
        self.connect()
        self.sync()
        self.run_tool("add", "Call home")
        s = self.run_tool("disconnect")
        self.assertTrue(s["connected"])
        self.assertIn("not sent", s["note"])
        s = self.run_tool("disconnect", "--yes")
        self.assertFalse(s["connected"])
        left = [p.name for p in self.home.rglob("*") if p.is_file() and p.stat().st_size]
        self.assertEqual(left, [])

    def test_as_a_program(self):
        r = subprocess.run([sys.executable, str(SCRIPT), "connect"], input=f"{self.url}\nhk_fake_read\n\n", capture_output=True, text=True, env=self.env, timeout=20)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertNotIn("hk_", r.stdout + r.stderr)
        r = subprocess.run([sys.executable, str(SCRIPT), "sync"], capture_output=True, text=True, env=self.env, timeout=20)
        s = json.loads(r.stdout)
        self.assertEqual((s["parts"]["hunter"]["v"]["level"], s["canQuest"]), (7, False))
        r = subprocess.run([sys.executable, str(SCRIPT), "nonsense"], capture_output=True, text=True, env=self.env, timeout=20)
        self.assertIn("usage", json.loads(r.stdout)["note"])

    def test_a_server_that_hangs_is_given_up(self):
        with socket.create_server(("127.0.0.1", 0)) as deaf:
            self.h.WHOLE = 0.3
            with self.assertRaises(self.h.NoAnswer):
                self.h.call(f"http://127.0.0.1:{deaf.getsockname()[1]}", "GET", "/v1/key", "hk_x")


if __name__ == "__main__":
    unittest.main()
