#!/usr/bin/env python3
"""The Hunter connection (spec 11), over Hunter's own API: version 1, revision 2 or later. Standard library only.

  hunter.py connect              asks for the address and the keys, checks them, saves them (in a terminal)
  hunter.py [flags] show         what is saved, without the network
  hunter.py [flags] sync         send what waits, then read today
  hunter.py [flags] done ID      report a quest done; the owner confirms it in the app
  hunter.py [flags] add TITLE    a new quest for today
  hunter.py --money spend TEXT   "45.50 Tea" as an expense
  hunter.py again N | drop N     send set-aside work again, or throw it away
  hunter.py disconnect [--yes]   forget the keys and everything saved
  flags: --money --workouts --month-start=N    which parts to read and keep

Everything but `connect` prints one JSON object: what is known, what waits, a line to show, and news to tell once.
done, add and spend only save (and return at once); sync sends, with the same id until there is an answer, so
nothing is lost and nothing is done twice. Keys are read in one place, key(), and never printed.
"""

import contextlib
import datetime as dt
import fcntl
import getpass
import http.client
import json
import os
import pathlib
import re
import signal
import sys
import time
import urllib.parse
import uuid

HOME = pathlib.Path(os.environ.get("HOME", "~")).expanduser()
CONFIG = pathlib.Path(os.environ.get("XDG_CONFIG_HOME") or HOME / ".config") / "os-rise"
STATE = pathlib.Path(os.environ.get("XDG_STATE_HOME") or HOME / ".local/state") / "os-rise"
COPY = pathlib.Path(os.environ.get("XDG_CACHE_HOME") or HOME / ".cache") / "os-rise/hunter.json"   # the last good answers
QUEUE = STATE / "hunter-queue.json"      # work not sent yet, oldest first
TOLD = STATE / "hunter-told.json"        # what was already told
NET, FILES = STATE / "hunter-net.lock", STATE / "hunter-files.lock"
ADDRESS = CONFIG / "hunter-address"
CONNECT, WHOLE = 10, 90                  # seconds: a sleeping free server needs up to a minute
WAITS = (5, 15, 30, 60)
PARTS = ("quests", "hunter", "finance", "workouts")
WAKING = "Waking Hunter up…"
OLD_SERVER, NEW_SERVER = "Hunter needs an update.", "OS Rise needs an update to talk to this Hunter."
DEAD_KEY = "The key no longer works. Make a new one in the app."
WRONG_ADDRESS = "Hunter is not at this address."


class NoAnswer(Exception):
    """Nothing usable came back: ask again later."""


class Bad(Exception):
    """A message for the owner."""


def now():
    return dt.datetime.now().astimezone()


def ms():
    return int(now().timestamp() * 1000)


# -- files

def load(path, empty):
    try:
        v = json.loads(path.read_text())
        return v if isinstance(v, type(empty)) else empty
    except (OSError, ValueError):
        return empty


def save(path, text):
    """Whole or not at all, and only for the owner."""
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_name(path.name + ".new")
    with os.fdopen(os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600), "w") as f:
        os.fchmod(f.fileno(), 0o600)
        f.write(text)
        f.flush()
        os.fsync(f.fileno())
    os.replace(tmp, path)


def save_json(path, v):
    save(path, json.dumps(v))


@contextlib.contextmanager
def only_one(lock, wait=True):
    lock.parent.mkdir(parents=True, exist_ok=True)
    with open(lock, "w") as f:
        try:
            fcntl.flock(f, fcntl.LOCK_EX | (0 if wait else fcntl.LOCK_NB))
        except BlockingIOError:
            yield False
            return
        yield True


def queue():
    try:
        v = json.loads(QUEUE.read_text())
        if isinstance(v, list):
            return v
    except FileNotFoundError:
        return []
    except ValueError:
        pass
    os.replace(QUEUE, QUEUE.with_name(f"{QUEUE.name}.broken-{ms()}"))   # typed work is never thrown away
    return []


@contextlib.contextmanager
def changing_queue():
    with only_one(FILES):
        q = queue()
        yield q
        save_json(QUEUE, q)


# -- the server

def address(text):
    """Only https, except for the pretend server on this computer."""
    try:
        u = urllib.parse.urlsplit(text.strip().rstrip("/"))
        u.port   # raises on nonsense
    except ValueError:
        u = None
    if not u or not u.hostname or u.username is not None or u.query or u.fragment or not (u.scheme == "https" or (u.scheme == "http" and u.hostname == "127.0.0.1")):
        raise Bad("The address must start with https:// and be a plain address.")
    return u.geturl()


def key_in(text):
    m = re.fullmatch(r"(?:Authorization: Bearer )?(hk_[!-~]+)", text.strip())
    if not m:
        raise Bad("A key starts with hk_. Copy it again from the app.")
    return m[1]


def key(which):
    """-> (key, a mark that changes when the file is replaced), or (None, 0). The only place that reads the keys."""
    path = CONFIG / f"hunter-{which}"
    try:
        with open(path) as f:
            st = os.fstat(f.fileno())
            if st.st_mode & 0o077:
                raise Bad(f"{path} must be private (chmod 600).")
            return key_in(f.read()), st.st_mtime_ns
    except FileNotFoundError:
        return None, 0


def call(base, method, path, secret, body=None, headers=None):
    """-> (status, JSON or None, headers). http.client: it follows no redirects and uses no proxy."""
    u = urllib.parse.urlsplit(base)
    conn = (http.client.HTTPSConnection if u.scheme == "https" else http.client.HTTPConnection)(u.hostname, u.port, timeout=CONNECT)

    def too_long(*_):
        raise TimeoutError
    before = signal.signal(signal.SIGALRM, too_long)
    signal.setitimer(signal.ITIMER_REAL, WHOLE)
    try:
        conn.connect()
        conn.sock.settimeout(WHOLE)
        h = {"Authorization": "Bearer " + secret, "Accept": "application/json", **(headers or {})}
        if body is not None:
            h["Content-Type"] = "application/json"
        conn.request(method, u.path + path, None if body is None else json.dumps(body), h)
        r = conn.getresponse()
        raw = r.read(5_000_000)
    except (OSError, http.client.HTTPException) as e:
        raise NoAnswer from e
    finally:
        signal.setitimer(signal.ITIMER_REAL, 0)
        signal.signal(signal.SIGALRM, before)
        conn.close()
    try:
        answer = json.loads(raw) if raw else None
    except ValueError:
        answer = None
    if r.status in (502, 503, 504) or (r.status == 200 and not isinstance(answer, dict)):
        raise NoAnswer
    return r.status, answer, r.headers


def message(answer):
    e = answer.get("error") if isinstance(answer, dict) else None
    return str(e.get("message") or "")[:300] if isinstance(e, dict) else ""


class Stop(Exception):
    """This round ends here. again: seconds until the next try, -1 for the usual steps, 0 for the next usual time."""

    def __init__(self, note, again=0):
        super().__init__(note)
        self.note, self.again = note, again


def trouble(status, answer, headers):
    """What every call has in common."""
    if status == 429:
        try:
            wait = min(3600, max(1, int(headers.get("Retry-After") or 60)))
        except ValueError:
            wait = 60
        raise Stop("", wait)
    if status >= 500:
        raise Stop("Hunter has a problem. It will be tried again.", -1)
    if 300 <= status < 400 or (status == 404 and not message(answer)):
        raise Stop(WRONG_ADDRESS)


def check_key(base, which, secret):
    """Ask what this key may do -> {scopes, expires_at}. Refuses keys that can do more than they should."""
    status, a, headers = call(base, "GET", "/v1/key", secret)
    if status == 401:
        raise Bad(DEAD_KEY)
    if status == 404 and message(a):
        raise Bad(OLD_SERVER)
    trouble(status, a, headers)
    if status != 200:
        raise Bad(message(a) or f"Hunter answered with {status}.")
    if a.get("version") != 1:
        raise Bad(NEW_SERVER)
    if not isinstance(a.get("revision"), int) or a["revision"] < 2:
        raise Bad(OLD_SERVER)
    scopes = [s for s in a.get("scopes") or [] if isinstance(s, str)]
    if which == "read" and (any(s.endswith(":write") for s in scopes) or not any(s.endswith(":read") for s in scopes)):
        raise Bad("The reading key must only read. Make one in the app without any permission to write.")
    if which == "write" and "workouts:write" in scopes:
        raise Bad("The writing key may add workouts, which pays XP at once. Make one in the app without that.")
    if which == "write" and not {"quests:write", "finance:write"} & set(scopes):
        raise Bad("The writing key may not add anything. Make one in the app that may add quests.")
    return {"scopes": scopes, "expires_at": a.get("expires_at")}


def moment(text):
    try:
        return dt.datetime.fromisoformat(str(text).replace("Z", "+00:00")).astimezone()
    except ValueError:
        return None


def nice(day):
    return f"{day.day} {day:%B}"


def checked(copy, base, which, fresh=False):
    """-> the key, checked once a day and whenever it was replaced. A dead key is left alone until there is a new one."""
    secret, mark = key(which)
    if not secret:
        return None
    keys = copy.setdefault("keys", {})
    k = keys.get(which) or {}
    if k.get("mark") != mark:
        k = {"mark": mark}
    if k.get("dead"):
        raise Bad(k["dead"])
    if fresh or k.get("day") != str(now().date()):
        try:
            k.update(check_key(base, which, secret), day=str(now().date()))
        except Bad as e:
            if str(e) == DEAD_KEY:
                keys[which] = died(k)
            raise Bad(keys[which]["dead"] if which in keys and keys[which].get("dead") else str(e)) from None
        keys[which] = k
    return secret


def died(k):
    end = moment(k.get("expires_at"))
    return {**k, "dead": "The key has expired. Make a new one in the app." if end and end <= now() else DEAD_KEY}


# -- work waiting to be sent

def expense(text):
    """'45.50 Tea' -> (4550, 'Tea'). Whole paise, never floating point."""
    m = re.fullmatch(r"₹?\s*(\d[\d,]{0,12})(?:\.(\d{1,2}))?(?:\s+(.*))?", text.strip(), re.S)
    paise = int(m[1].replace(",", "")) * 100 + int((m[2] or "").ljust(2, "0")) if m else 0
    if not paise:
        raise Bad("Write the amount first, such as 45.50 Tea.")
    return paise, (m[3] or "").strip()[:200]


def entry(kind, quest, text, body):
    return {"n": uuid.uuid4().hex[:8], "kind": kind, "quest": quest, "text": text, "body": body, "made_at": ms()}


def may_write():
    if not (CONFIG / "hunter-write").exists():
        raise Bad("Without a writing key Hunter can only be looked at. Connect again to add one.")


def add(title):
    may_write()
    title = title.strip()
    if not 0 < len(title) <= 500:
        raise Bad("A quest needs a title of at most 500 letters.")
    with changing_queue() as q:
        q.append(entry("quest", str(uuid.uuid4()), title, {"title": title, "due_date": str(now().date())}))


def spend(text):
    may_write()
    paise, note = expense(text)
    body = {"type": "expense", "amount": paise, "occurred_on": str(now().date()), **({"note": note} if note else {})}
    with changing_queue() as q:
        q.append(entry("money", str(uuid.uuid4()), f"₹{paise // 100:,}.{paise % 100:02} {note}".strip(), body))


def done(quest):
    may_write()
    try:
        quest = str(uuid.UUID(quest))
    except ValueError:
        raise Bad("That quest is not known.") from None
    known = load(COPY, {}).get("parts", {}).get("quests", {}).get("v", {}).get("today", [])
    with changing_queue() as q:
        mine = [e for e in q if e["kind"] == "done" and e["quest"] == quest]
        if any("aside" not in e for e in mine):
            return   # one press is enough
        q[:] = [e for e in q if e not in mine]
        title = next((t["title"] for t in known if t["id"] == quest), None) or next((e["text"] for e in q if e["quest"] == quest), "A quest")
        q.append(entry("done", quest, title, {"completion_id": str(uuid.uuid4()), "on": str(now().date())}))


def with_its_reports(q, n):
    """An entry, and for a new quest also the reports about it."""
    e = next((e for e in q if e["n"] == n), None)
    return [] if not e else [x for x in q if x is e or (e["kind"] == "quest" and x["quest"] == e["quest"])]


def again(n):
    with changing_queue() as q:
        for e in with_its_reports(q, n):
            e.pop("aside", None)
            e.pop("tries", None)
            e["again_at"] = ms()


def drop(n):
    with changing_queue() as q:
        gone = with_its_reports(q, n)
        q[:] = [e for e in q if e not in gone]


def condition(e):
    too_old = ms() - e.get("again_at", e["made_at"]) > 7 * 86400_000
    return "aside" if "aside" in e else "old" if too_old else "waiting"


def update(n, change):
    with changing_queue() as q:
        change(q, with_its_reports(q, n))


def aside(n, why):
    def change(q, mine):
        for e in mine:
            e["aside"] = why
    update(n, change)


def remove(n):
    update(n, lambda q, mine: q.remove(next(e for e in q if e["n"] == n)) if mine else None)


def send(base, secret, events):
    """Oldest first, the same id every time. Raises Stop when the rest has to wait."""
    while True:
        e = next((e for e in queue() if condition(e) == "waiting"), None)
        if not e:
            return
        n = e["n"]
        if e["kind"] == "done":
            status, a, headers = call(base, "POST", f"/v1/quests/{e['quest']}/complete", secret, e["body"])
        else:   # without If-None-Match the server would change something that is there already
            what = "quests" if e["kind"] == "quest" else "transactions"
            status, a, headers = call(base, "PUT", f"/v1/{what}/{e['quest']}", secret, e["body"], {"If-None-Match": "*"})
        if status in (200, 410):
            remove(n)
        elif status == 401:
            raise Bad(DEAD_KEY)
        elif status == 403:
            aside(n, "This key may not add that.")
        elif status == 404 and message(a) and e["kind"] == "done":
            remove(n)
            events.append({"kind": "text", "text": f"“{e['text']}” is gone from Hunter, so there was nothing to report."})
        elif status == 409 and not e.get("renamed"):
            new = str(uuid.uuid4())

            def rename(q, mine):
                for x in mine:
                    x.update(quest=new, renamed=True)
            update(n, rename)
        elif status == 500:
            update(n, lambda q, mine: [x.update(tries=x.get("tries", 0) + 1) for x in mine[:1]])
            trouble(status, a, headers)
        else:
            trouble(status, a, headers)
            aside(n, message(a) or f"Hunter answered with {status}.")


# -- reading

def read(copy, base, secret, flags):
    on = str(now().date())
    path = f"/v1/today?on={on}&month_start={flags['month_start']}"
    tag_for = [base, path, copy["keys"]["read"]["mark"], flags["money"], flags["workouts"]]
    same = copy.get("tag") if copy.get("tag_for") == tag_for else None
    status, a, headers = call(base, "GET", path, secret, headers={"If-None-Match": same} if same else None)
    if status == 304 and same:
        for p in copy["parts"].values():
            p["at"] = ms()
        return set(copy["parts"])
    if status == 401:
        copy["keys"]["read"] = died(copy["keys"]["read"])
        raise Bad(copy["keys"]["read"]["dead"])
    if status == 403:
        raise Bad("This key may not read that.")
    trouble(status, a, headers)
    if status in (400, 422):
        raise Bad(f"Hunter refused today's date. Is this computer's clock right? {message(a)}".strip())
    if status != 200:
        raise Bad(message(a) or f"Hunter answered with {status}.")
    if not isinstance(a.get("revision"), int) or a["revision"] < 2:
        raise Bad(OLD_SERVER)
    failed = a.get("failed") or []
    parts, fresh = {}, set()
    for name in PARTS:
        if not wanted(name, flags):
            continue
        if isinstance(a.get(name), dict):
            parts[name] = {"at": ms(), "on": on, "v": a[name]}
            fresh.add(name)
        elif name in failed and name in copy["parts"]:
            parts[name] = copy["parts"][name]
    copy.update(parts=parts, tag=None if failed else headers.get("ETag"), tag_for=tag_for)
    return fresh


def wanted(name, flags):
    return flags["money"] if name == "finance" else flags["workouts"] if name == "workouts" else True


def news(parts, fresh):
    """Compare with what was told, save that, and only then give the news: better one lost than one twice.
    Whatever is seen for the first time is only remembered."""
    told, before, out, t = load(TOLD, {}), None, [], ms()
    before = json.dumps(told, sort_keys=True)
    today = str(now().date())
    week = {k: v for k, v in told.items() if k in ("shown", "reported")}

    def unseen(name, ids):
        first, seen = name not in week, {i: at for i, at in week.get(name, {}).items() if t - at < 8 * 86400_000 or i in ids}
        fresh_ids = [i for i in ids if i not in seen]
        told[name] = {**seen, **dict.fromkeys(fresh_ids, t)}
        return [] if first else fresh_ids

    if "quests" in fresh:
        v = parts["quests"]["v"]
        ended = {f["id"]: f for f in v.get("finished") or []}
        ids = unseen("shown", list(ended))
        if ids:
            out.append({"kind": "finished", "titles": [ended[i].get("title") or "A quest" for i in ids], "quests": [ended[i].get("quest_id") for i in ids]})
        reported = {f"{q['id']} {q['reported_at']}": q for q in v.get("today") or [] if q.get("reported_at")}
        ids = unseen("reported", list(reported))
        if ids:
            out.append({"kind": "waiting", "titles": [reported[i]["title"] for i in ids]})
    if "hunter" in fresh:
        v = parts["hunter"]["v"]
        if v["level"] > told.get("top_level", v["level"]):
            out.append({"kind": "level", "level": v["level"], "rank": v["rank"]})
        told["top_level"] = max(v["level"], told.get("top_level", 0))
        broken = v["streak_state"] == "broken"
        if broken and told.get("streak_broken") is False:
            out.append({"kind": "broken"})
        told["streak_broken"] = broken
    h = parts.get("hunter")
    if h and h["on"] == today and h["v"]["streak_state"] == "ends_today" and now().hour >= 18 and told.get("streak_warned") != today:
        if before != "{}":
            out.append({"kind": "streak", "days": h["v"]["streak"]})
        told["streak_warned"] = today
    if "finance" in fresh:
        n = parts["finance"]["v"]["unreviewed"]
        if n > told.get("unreviewed", n):
            out.append({"kind": "money", "count": n})
        told["unreviewed"] = n
    if json.dumps(told, sort_keys=True) != before:
        save_json(TOLD, told)
    return out


def sync(flags):
    """-> (note, again, events)"""
    base = saved_address()
    if not base:
        return "", 0, []
    copy = load(COPY, {})
    copy.setdefault("parts", {})
    copy["parts"] = {k: p for k, p in copy["parts"].items() if wanted(k, flags)}   # switched off: gone from the file too
    events, notes, again_in, fresh = [], [], 0, set()
    wait = copy.get("wait_until", 0) - ms()
    if wait > 0:
        save_json(COPY, copy)
        return "", wait // 1000 + 1, news(copy["parts"], fresh)
    try:
        failed_write = False
        try:
            if any(condition(e) == "waiting" for e in queue()):
                secret = checked(copy, base, "write", fresh=True)   # also: is this server new enough to send twice?
                if secret:
                    send(base, secret, events)
            else:
                checked(copy, base, "write")
        except Bad as e:
            if str(e) == DEAD_KEY and "write" in copy.get("keys", {}):
                copy["keys"]["write"] = died(copy["keys"]["write"])
            notes.append(str(e))
        except Stop as e:
            if e.again != -1:
                raise
            failed_write = True
            again_in = -1
            notes.append(e.note)
        secret = checked(copy, base, "read")
        if secret:
            fresh = read(copy, base, secret, flags)
        if failed_write:   # reading works, so it is this one entry
            for e in [e for e in queue() if e.get("tries", 0) >= 5 and "aside" not in e]:
                aside(e["n"], "Hunter has a problem with this one.")
    except NoAnswer:
        notes, again_in = [WAKING], -1
    except Stop as e:
        notes, again_in = [e.note], e.again
        if e.again > 0:
            copy["wait_until"] = ms() + e.again * 1000
    except Bad as e:
        notes.append(str(e))
    save_json(COPY, copy)
    return next((n for n in reversed(notes) if n), ""), again_in, events + news(copy["parts"], fresh)


# -- connecting

def saved_address():
    try:
        base = address(ADDRESS.read_text())
    except (FileNotFoundError, Bad):
        return None
    return base if (CONFIG / "hunter-read").exists() else None


def connect(answers):
    """answers: address, reading key, writing key or nothing. Saves only what works."""
    try:
        base = address(answers[0] or saved_address() or "")
        old = saved_address()
        if old and old != base:
            raise Bad("This is another address than now. Disconnect first.")
        secrets = {"read": key_in(answers[1])}
        if answers[2].strip():
            secrets["write"] = key_in(answers[2])
        may = {}
        for which, secret in secrets.items():
            for wait in (*WAITS, None):
                try:
                    may[which] = check_key(base, which, secret)
                    break
                except (NoAnswer, Stop) as e:
                    again_in = getattr(e, "again", -1)
                    if wait is None or again_in == 0:
                        raise Bad(getattr(e, "note", "") or "Hunter does not answer. Is the address right?") from None
                    print(WAKING, flush=True)
                    time.sleep(max(wait, again_in))
    except Bad as e:
        print(f"Not connected. {e}")
        return False
    CONFIG.mkdir(parents=True, exist_ok=True)
    os.chmod(CONFIG, 0o700)
    save(ADDRESS, base + "\n")
    for which, secret in secrets.items():
        save(CONFIG / f"hunter-{which}", f"Authorization: Bearer {secret}\n")
    print("Connected. It can read: " + ", ".join(s.split(":")[0] for s in may["read"]["scopes"]) + ".")
    print("It can add: " + ", ".join(s.split(":")[0] for s in may["write"]["scopes"]) + "." if "write" in may else "Without a writing key it only shows things.")
    return True


def ask():
    """The three answers, typed in a terminal or given as three lines."""
    if not sys.stdin.isatty():
        return [(sys.stdin.readline()).strip() for _ in range(3)]
    print("Make two keys in the Hunter app: Settings > Connected apps. What you paste stays invisible.\n")
    old = saved_address()
    return [input(f"Address{f' [{old}]' if old else ''}: "), getpass.getpass("Reading key: "), getpass.getpass("Writing key (Enter for none): ")]


def disconnect(sure):
    waiting = len(queue())
    if waiting and not sure:
        raise Bad(f"{waiting} {'thing was' if waiting == 1 else 'things were'} not sent yet and would be lost.")
    with only_one(NET, wait=False) as mine:
        if not mine:
            raise Bad("Hunter is busy. Try again in a moment.")
        for path in (CONFIG / "hunter-read", CONFIG / "hunter-write", ADDRESS, COPY, TOLD, QUEUE):
            path.unlink(missing_ok=True)


# -- answers for the cockpit

def known(flags):
    copy = load(COPY, {})
    parts = {k: p for k, p in copy.get("parts", {}).items() if wanted(k, flags)}
    keys = copy.get("keys", {})
    w = keys.get("write", {})
    can = w.get("scopes", []) if (CONFIG / "hunter-write").exists() and not w.get("dead") else []
    ends = min((m for m in (moment(k.get("expires_at")) for k in keys.values()) if m), default=None)
    soon = ends and dt.timedelta(0) < ends - now() < dt.timedelta(days=7)
    return {
        "connected": bool(saved_address()), "canQuest": "quests:write" in can, "canMoney": flags["money"] and "finance:write" in can,
        "parts": parts, "queue": [{"n": e["n"], "kind": e["kind"], "quest": e["quest"], "text": e["text"], "state": condition(e), "why": e.get("aside", "")} for e in queue()],
        "note": f"A Hunter key stops working on {nice(ends)}. Make a new one in the app." if soon else "",
    }


def run(a, flags):
    events, note, again_in, busy, ok = [], "", 0, False, True
    try:
        if a[:1] == ["sync"] and len(a) == 1:
            with only_one(NET, wait=False) as mine:
                if mine:
                    note, again_in, events = sync(flags)
                busy = not mine
        elif a[:1] == ["done"] and len(a) == 2:
            done(a[1])
        elif a[:1] == ["add"] and len(a) == 2:
            add(a[1])
        elif a[:1] == ["spend"] and len(a) == 2:
            if not flags["money"]:
                raise Bad("Money is switched off in the settings.")
            spend(a[1])
        elif a[:1] in (["again"], ["drop"]) and len(a) == 2:
            {"again": again, "drop": drop}[a[0]](a[1])
        elif a[:1] == ["disconnect"] and a[1:] in ([], ["--yes"]):
            disconnect(len(a) == 2)
        elif a != ["show"]:
            raise Bad("usage: hunter.py connect | show | sync | done | add | spend | again | drop | disconnect")
    except Bad as e:
        note, ok = str(e), False
    except Exception as e:   # the panel must always get an answer, and never a key
        note, ok = f"The Hunter helper failed: {type(e).__name__}", False
    s = known(flags)
    return {**s, "note": note or s["note"], "again": again_in, "busy": busy, "events": events, "ok": ok}


def main(argv):
    flags = {"money": False, "workouts": False, "month_start": 1}
    while argv and argv[0].startswith("--"):
        f, argv = argv[0], argv[1:]
        if f in ("--money", "--workouts"):
            flags[f[2:]] = True
        elif re.fullmatch(r"--month-start=\d{1,2}", f):
            flags["month_start"] = min(28, max(1, int(f.split("=")[1])))
    print(json.dumps(run(argv, flags)))


if __name__ == "__main__":
    if sys.argv[1:] == ["connect"]:
        try:
            ok = connect(ask())
        except (KeyboardInterrupt, EOFError):
            ok = False
        sys.exit(0 if ok else 1)
    main(sys.argv[1:])
