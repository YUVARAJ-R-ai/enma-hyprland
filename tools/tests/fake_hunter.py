#!/usr/bin/env python3
"""A pretend Hunter server with made-up data, for building OS Rise. Python's standard library only.

  python3 fake_hunter.py                     a normal day on http://127.0.0.1:8787
  python3 fake_hunter.py offline             start in another situation
  curl http://127.0.0.1:8787/fake            list the situations and show the current one
  curl http://127.0.0.1:8787/fake/level-up   switch while it runs

Keys: hk_fake_read, hk_fake_read_no_money, hk_fake_write. Any other key is wrong.
What is added stays until a restart, or until /fake/reset, empty, quest-finishes or level-up.
Not acted out: a finished repeating quest coming round again, and the limit of 120 calls a minute.
backend/test/fake.test.ts checks these answers against the real server's.
"""
import argparse
import datetime as dt
import hashlib
import json
import re
import threading
import time
import uuid
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qsl, urlsplit

SITUATIONS = {
    "normal": "a normal day",
    "empty": "a new account with nothing in it",
    "waking": "a quick 502, then a long wait (--wake seconds), then all is well",
    "offline": "the connection drops without an answer. Stop this program to have it refused instead",
    "wrong-key": "401 for every key",
    "expired-key": "401 for every key. The real server does not say which of the two it is",
    "no-permission": "the reading key sees only the hunter part, the writing key cannot add expenses",
    "too-many": "429 for 5 seconds from the first call, then all is well",
    "server-error": "500 for every call",
    "broken-json": "the work is done, but the answer is cut off halfway",
    "older-server": "a server from before revision 2",
    "newer-field": "a server with fields and a part you do not know",
    "quest-finishes": "a fresh day. After the first read, a reported quest is confirmed",
    "level-up": "a fresh day. After the first read, a quest is finished and the level goes up",
    "money-fails": "the money part cannot be read, the others can",
    "lost-answer": "each add or report is done, but the first answer to it is lost",
    "deleted": "410 for every add, as if its owner had deleted it since",
}
READ = ["quests:read", "stats:read", "finance:read", "workouts:read"]
KEYS = {
    "hk_fake_read": ("OS Rise reads", READ),
    "hk_fake_read_no_money": ("OS Rise reads", ["quests:read", "stats:read", "workouts:read"]),
    "hk_fake_write": ("OS Rise writes", ["quests:write", "finance:write"]),
}
XP = {"E": 50, "D": 100, "C": 150, "B": 200, "A": 250, "S": 400}
RANKS = [(50, "S"), (35, "A"), (25, "B"), (15, "C"), (8, "D"), (1, "E")]
QUEST_FIELDS = {"title", "notes", "due_date", "due_time", "is_important", "difficulty", "category"}
QUEST_OWNER_FIELDS = {"type", "recurrence_type", "boss_id", "reminder_minutes", "completed", "failed"}
MONEY_FIELDS = {"type", "amount", "category", "note", "payee", "occurred_on", "occurred_time"}


class Refuse(Exception):
    def __init__(self, status, code, message, headers=None):
        super().__init__(message)
        self.status, self.code, self.message, self.headers = status, code, message, headers or {}


INVALID = lambda what: Refuse(422, "invalid", f"{what}: not allowed")
NOT_ALLOWED = lambda: Refuse(403, "not_allowed", "This key is not allowed to do that")
now = lambda: dt.datetime.now(dt.timezone.utc).isoformat(timespec="milliseconds").replace("+00:00", "Z")


def a_day(value, what):
    try:
        if re.fullmatch(r"\d{4}-\d\d-\d\d", value):
            return dt.date.fromisoformat(value)
    except (TypeError, ValueError):
        pass
    raise INVALID(what)


def not_future(value, what="on"):
    day = a_day(value, what)
    if day > dt.datetime.now(dt.timezone.utc).date() + dt.timedelta(days=1):
        raise Refuse(422, "invalid", f"{what}: That day has not happened yet")
    return day


class Day:
    """Everything one made-up person has."""

    def __init__(self, today, empty=False):
        self.quests, self.finished, self.money, self.workouts = [], [], [], []
        self.level, self.xp, self.gold, self.streak, self.last_seen = 1, 0, 0, 0, None
        self.has_account, self.owed, self.budget = not empty, 0, None
        if empty:
            return
        d = lambda n: today + dt.timedelta(days=n)
        self.level, self.xp, self.gold, self.streak, self.last_seen = 7, 1310, 240, 12, d(-1)
        self.add_quest(1, "Reply to the landlord", d(-2), difficulty="D")
        self.add_quest(2, "Morning stretch", d(0), due_time="07:30:00")
        self.add_quest(3, "Water the plants", d(0), reported_at=now())
        self.add_quest(4, "Read 20 pages", d(0), difficulty="C", is_important=True)
        self.add_quest(5, "Book train tickets", d(3))
        for n, title, day in ((7, "Clean the desk", d(-1)), (6, "Buy groceries", d(0))):
            self.finish(self.add_quest(n, title, day), day, f"00000000-0000-4000-9000-00000000000{n}")
        self.level, self.xp, self.gold = 7, 1310, 240
        # The first one is from earlier this month, also when today is the 1st.
        self.money = [{"on": today.replace(day=1), "own": 120000, "reviewed": True}, {"on": today, "own": 18000, "reviewed": False}]
        self.owed, self.budget = 25000, 1500000
        self.workouts = [d(-1), d(-3)]

    def add_quest(self, n, title, due, **more):
        qid = n if isinstance(n, str) else f"00000000-0000-4000-8000-00000000000{n}"
        quest = {"id": qid, "title": title, "due": due, "due_time": None, "is_important": False, "difficulty": "E", "category": "WORK", "notes": None, "reported_at": None, "done_on": None, **more}
        self.quests.append(quest)
        return quest

    def finish(self, quest, on, completion=None):
        xp = XP[quest["difficulty"]]
        quest.update(done_on=on, reported_at=None)
        self.finished.insert(0, {"id": completion or str(uuid.uuid4()), "quest_id": quest["id"], "title": quest["title"], "on": str(on), "at": now(), "xp": xp})
        self.xp, self.gold = self.xp + xp, self.gold + xp // 2
        while self.xp >= self.level * 200:
            self.xp -= self.level * 200
            self.level += 1

    def quest(self, qid):
        return next((q for q in self.quests if q["id"] == qid), None)

    def read_quests(self, on):
        still_open = sorted((q for q in self.quests if not q["done_on"]), key=lambda q: (str(q["due"] or "~"), q["due_time"] or "~", not q["is_important"], q["id"]))
        today = [q for q in still_open if (q["due"] and q["due"] <= on) or q["reported_at"]]
        short = lambda q: {"id": q["id"], "title": q["title"], "due_date": q["due"] and str(q["due"]), "due_time": q["due_time"], "important": q["is_important"]}
        return {
            "due": sum(q["due"] == on for q in still_open),
            "overdue": sum(bool(q["due"]) and q["due"] < on for q in still_open),
            "done": sum(q["done_on"] == on for q in self.quests),
            "waiting": sum(bool(q["reported_at"]) for q in still_open),
            "today_total": len(today),
            "next": [short(q) for q in still_open[:5]],
            "today": [{**short(q), "difficulty": q["difficulty"], "xp": XP[q["difficulty"]], "reported_at": q["reported_at"]} for q in today[:50]],
            "finished": self.finished[:20],
        }

    def read_hunter(self, on):
        gap = (on - self.last_seen).days if self.last_seen else 0
        return {
            "level": self.level, "xp": self.xp, "gold": self.gold, "streak": self.streak, "checked_in": self.last_seen == on,
            "rank": next(rank for start, rank in RANKS if self.level >= start), "xp_needed": self.level * 200,
            "streak_state": "broken" if gap > 1 else "ends_today" if gap == 1 else "safe",
        }

    def read_finance(self, on, month_start):
        first = on.replace(day=month_start)
        if first > on:
            first = (first.replace(day=1) - dt.timedelta(days=1)).replace(day=month_start)
        end = (first.replace(day=1) + dt.timedelta(days=32)).replace(day=month_start)
        month = sum(m["own"] for m in self.money if first <= m["on"] < end)
        return {
            "spent_today": sum(m["own"] for m in self.money[1:] if m["on"] == on), "spent_month": month,
            "budget_left": None if self.budget is None else self.budget - month, "owed_to_you": self.owed,
            "unreviewed": sum(not m["reviewed"] for m in self.money),
        }

    def read_workouts(self, on):
        monday = on - dt.timedelta(days=on.weekday())
        return {"last_on": str(max(self.workouts)) if self.workouts else None, "this_week": sum(w >= monday for w in self.workouts)}


class Server:
    def __init__(self, situation, today, wake):
        self.lock, self.today, self.wake = threading.Lock(), today, wake
        self.day, self.empty_day, self.expenses, self.answered = Day(today), Day(today, empty=True), {}, set()
        self.expires = (dt.datetime.now(dt.timezone.utc) + dt.timedelta(days=60)).isoformat(timespec="milliseconds").replace("+00:00", "Z")
        self.switch(situation)

    def switch(self, situation):
        if situation in ("reset", "empty", "quest-finishes", "level-up"):
            self.day, self.empty_day, self.expenses, self.answered = Day(self.today), Day(self.today, empty=True), {}, set()
        self.situation = "normal" if situation == "reset" else situation
        self.first_call, self.reads = None, 0

    def data(self):
        return self.empty_day if self.situation == "empty" else self.day

    def scopes(self, key):
        if self.situation == "no-permission":
            return ["quests:write"] if key == "hk_fake_write" else ["stats:read"]
        return KEYS[key][1]

    def answer(self, method, path, query, key, headers, raw):
        """(status, body, headers) as the real server would."""
        s = self.situation
        if s == "server-error":
            raise Refuse(500, "server_error", "Something went wrong here")
        if s == "too-many":
            self.first_call = self.first_call or time.monotonic()
            left = 5 - (time.monotonic() - self.first_call)
            if left > 0:
                raise Refuse(429, "slow_down", "Too many tries. Wait a little and try again", {"retry-after": str(int(left) + 1)})
        known = re.fullmatch(r"/v1/(key|today|wallets|quests|transactions|keys|check-in|me)(/[^/]+)?(/complete)?", path)
        if not known or (path == "/v1/key" and s == "older-server"):
            raise Refuse(404, "not_found", "Not found")
        if key not in KEYS or s in ("wrong-key", "expired-key"):
            raise Refuse(401, "sign_in_required", "Sign in first")
        scopes = self.scopes(key)

        if (method, path) == ("GET", "/v1/key"):
            return 200, {"name": KEYS[key][0], "scopes": scopes, "expires_at": self.expires, "version": 1, "revision": 3 if s == "newer-field" else 2}, {}
        if (method, path) == ("GET", "/v1/today"):
            return self.read_today(scopes, query, headers)
        what, rest, act = known.groups()
        need = {"quests": "quests:write", "transactions": "finance:write"}.get(what)
        if not rest or need not in scopes or (method, act) not in (("PUT", None), ("POST", "/complete")):
            raise NOT_ALLOWED()
        try:
            body = json.loads(raw)
        except ValueError:
            raise Refuse(400, "not_json", "Send JSON") from None
        try:
            row = str(uuid.UUID(rest[1:]))
        except ValueError:
            raise Refuse(404, "not_found", "Not found") from None
        if not isinstance(body, dict):
            raise INVALID("body")
        if act:
            return 200, self.report(row, body), {}
        only_add = headers.get("if-none-match") == "*" and s != "older-server"
        return 200, (self.add_quest if what == "quests" else self.add_expense)(row, body, only_add), {}

    def read_today(self, scopes, query, headers):
        s, data = self.situation, self.data()
        if not any(scope in READ for scope in scopes):
            raise NOT_ALLOWED()
        on = not_future(query.get("on"))
        start = query.get("month_start", "1")
        if not start.isdigit() or not 1 <= int(start) <= 28:
            raise INVALID("month_start")
        body = {"on": str(on), "revision": 3 if s == "newer-field" else 2, "failed": []}
        parts = {"quests": lambda: data.read_quests(on), "hunter": lambda: data.read_hunter(on), "finance": lambda: data.read_finance(on, int(start)), "workouts": lambda: data.read_workouts(on)}
        for scope, name in zip(READ, ("quests", "hunter", "finance", "workouts")):
            if scope not in scopes:
                continue
            if name == "finance" and s == "money-fails":
                body["failed"].append(name)
            else:
                body[name] = parts[name]()
        if s == "older-server":
            for name in ("revision", "failed"):
                del body[name]
            for part, new in (("quests", ("waiting", "today_total", "today", "finished")), ("hunter", ("rank", "xp_needed", "streak_state"))):
                for name in new:
                    body.get(part, {}).pop(name, None)
        if s == "newer-field":
            body["sleep"] = {"hours": 7.5}
            for quest in body.get("quests", {}).get("today", []):
                quest["mood"] = "calm"
        body = json.loads(json.dumps(body))  # As it is now, before the change below.
        self.reads += 1
        if self.reads == 1 and s in ("quest-finishes", "level-up"):
            data.finish(data.quests[2 if s == "quest-finishes" else 3], on)
        if s == "older-server":
            return 200, body, {}
        tag = '"' + hashlib.sha1(json.dumps(body).encode()).hexdigest() + '"'
        same = tag in headers.get("if-none-match", "").replace("W/", "").split(", ")
        return (304, None, {"etag": tag}) if same else (200, body, {"etag": tag})

    def add_quest(self, row, body, only_add):
        if body.keys() - QUEST_FIELDS - QUEST_OWNER_FIELDS:
            raise INVALID("body")
        title = body.get("title")
        if "title" in body and not (isinstance(title, str) and 0 < len(title.strip()) <= 500):
            raise INVALID("title")
        if body.get("difficulty", "E") not in XP:
            raise INVALID("difficulty")
        if body.get("category", "WORK") not in ("FITNESS", "STUDY", "WORK", "HEALTH", "SOCIAL", "CREATIVITY"):
            raise INVALID("category")
        if not isinstance(body.get("is_important", False), bool):
            raise INVALID("is_important")
        self.check_time(body.get("due_time"), "due_time")
        due = body.get("due_date") and a_day(body["due_date"], "due_date")
        if due and not 2000 <= due.year < 2200:
            raise INVALID("due_date")
        data = self.data()
        quest = data.quest(row)
        if not (quest and only_add):
            if self.situation == "deleted" and only_add:
                raise Refuse(410, "deleted", "This was added before and has been deleted since")
            if body.keys() & QUEST_OWNER_FIELDS:
                raise NOT_ALLOWED()
            if not quest and title is None:
                raise INVALID("title")
            changes = {k: v for k, v in body.items() if k not in ("due_date", "title")}
            if title is not None:
                changes["title"] = title.strip()
            if "due_date" in body:
                changes["due"] = due
            if changes.get("due_time") and len(changes["due_time"]) == 5:
                changes["due_time"] += ":00"
            if quest:
                quest.update(changes)
            else:
                quest = data.add_quest(row, changes.pop("title"), changes.pop("due", None), **changes)
        return {"id": row, "title": quest["title"], "due_date": quest["due"] and str(quest["due"]), "due_time": quest["due_time"], "is_important": quest["is_important"],
                "difficulty": quest["difficulty"], "category": quest["category"], "notes": quest["notes"], "completed": bool(quest["done_on"]), "agent_done_at": quest["reported_at"]}

    def report(self, row, body):
        if body.keys() - {"completion_id", "on", "close_steps"}:
            raise INVALID("body")
        try:
            uuid.UUID(body["completion_id"])
        except (KeyError, ValueError, AttributeError, TypeError):
            raise INVALID("completion_id") from None
        not_future(body.get("on"))
        quest = self.data().quest(row)
        if not quest:
            raise Refuse(404, "not_found", "Not found")
        applied = not quest["done_on"] and not quest["reported_at"]
        if applied:
            quest["reported_at"] = now()
        return {"applied": applied, "pending_confirmation": True}

    def add_expense(self, row, body, only_add):
        if body.keys() - MONEY_FIELDS - {"wallet_id"}:
            raise INVALID("body")
        amount = body.get("amount")
        if "amount" in body and (type(amount) is not int or amount == 0 or abs(amount) > 10**14):
            raise INVALID("amount")
        if body.get("type", "expense") not in ("income", "expense"):
            raise INVALID("type")
        if "category" in body and not (isinstance(body["category"], str) and 0 < len(body["category"].strip()) <= 50):
            raise INVALID("category")
        on = a_day(body["occurred_on"], "occurred_on") if "occurred_on" in body else self.today
        self.check_time(body.get("occurred_time"), "occurred_time")
        entry = self.expenses.get(row)
        if entry and only_add:
            return entry
        if self.situation == "deleted" and only_add:
            raise Refuse(410, "deleted", "This was added before and has been deleted since")
        if self.situation == "older-server" and "wallet_id" not in body:
            raise INVALID("wallet_id")
        if not self.data().has_account:
            raise Refuse(422, "refused", "Add an account in the app first")
        if amount is None:
            raise INVALID("amount")
        if amount < 0 and body.get("type") == "income":
            raise Refuse(422, "refused", "Only an expense or an adjustment can be below zero")
        self.expenses[row] = entry = {"id": row, "type": "expense", "category": "Other", "note": None, "payee": None, "occurred_time": None, **body,
                                      "occurred_on": str(on), "wallet_id": "00000000-0000-4000-a000-000000000001", "reviewed": False}
        self.data().money.append({"on": on, "own": amount if entry["type"] == "expense" else 0, "reviewed": False})
        return entry

    @staticmethod
    def check_time(value, what):
        if value is not None and not re.fullmatch(r"([01]\d|2[0-3]):[0-5]\d(:[0-5]\d)?", str(value)):
            raise INVALID(what)


def handler(server):
    class Handler(BaseHTTPRequestHandler):
        protocol_version = "HTTP/1.1"

        def handle_call(self):
            url = urlsplit(self.path)
            raw = self.rfile.read(int(self.headers.get("content-length") or 0))
            if url.path == "/fake" or url.path.startswith("/fake/"):
                return self.control(url.path[6:])
            if server.situation == "offline":
                return self.drop()
            if url.path == "/health":
                return self.send(200, {"ok": True})
            if server.situation == "waking":
                with server.lock:
                    first = server.first_call is None
                    server.first_call = server.first_call or time.monotonic()
                if first:
                    return self.send(502, "<html><body>Bad Gateway</body></html>", {"content-type": "text/html"})
                time.sleep(max(0, server.first_call + server.wake - time.monotonic()))
            key = re.sub("^Bearer ", "", self.headers.get("authorization") or "")
            headers = {k.lower(): v for k, v in self.headers.items()}
            with server.lock:
                try:
                    status, body, more = server.answer(self.command, url.path, dict(parse_qsl(url.query)), key, headers, raw)
                except Refuse as e:
                    status, more = e.status, e.headers
                    body = {"error": {"code": e.code, "message": e.message, "id": str(uuid.uuid4())}}
                lost = server.situation == "lost-answer" and self.command != "GET" and status == 200 and url.path not in server.answered
                if lost:
                    server.answered.add(url.path)
            if lost:
                return self.drop()
            if server.situation == "broken-json" and body is not None:
                text = json.dumps(body)
                return self.send(status, text[: len(text) // 2], more)
            self.send(status, body, more)

        do_GET = do_PUT = do_POST = do_PATCH = do_DELETE = handle_call

        def control(self, name):
            if name and name != "reset" and name not in SITUATIONS:
                return self.send(404, {"unknown": name, "situations": SITUATIONS})
            with server.lock:
                if name:
                    server.switch(name)
                self.send(200, {"now": server.situation, "situations": SITUATIONS})

        def drop(self):
            self.close_connection = True

        def send(self, status, body, headers=None):
            data = b"" if body is None else (body if isinstance(body, str) else json.dumps(body)).encode()
            self.send_response(status)
            for name, value in {"content-type": "application/json", "cache-control": "no-store", **(headers or {})}.items():
                self.send_header(name, value)
            if status != 304:
                self.send_header("content-length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)

        def log_message(self, form, *args):
            print(f"[{server.situation}] {self.command} {self.path} {args[1] if len(args) > 1 else ''}", flush=True)

    return Handler


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter,
                                epilog="situations:\n" + "\n".join(f"  {k:15} {v}" for k, v in SITUATIONS.items()))
    p.add_argument("situation", nargs="?", default="normal", choices=SITUATIONS, metavar="situation")
    p.add_argument("--port", type=int, default=8787)
    p.add_argument("--wake", type=float, default=17, help="seconds to wake up")
    p.add_argument("--day", type=dt.date.fromisoformat, default=dt.date.today(), help="the made-up person's today, yyyy-mm-dd")
    a = p.parse_args()
    http = ThreadingHTTPServer(("127.0.0.1", a.port), handler(Server(a.situation, a.day, a.wake)))
    print(f"Pretend Hunter on http://127.0.0.1:{http.server_port}, acting out: {a.situation}", flush=True)
    try:
        http.serve_forever()
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()
