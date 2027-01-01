"""Videos in the owner's folders, the ones started in mpv first, then the newest.

args: folders. stdout: [{"path", "name", "folder", "at"}], at = seconds where mpv stopped"""
import hashlib
import json
import os
import pathlib
import re
import sys

KINDS = {".mkv", ".mp4", ".webm", ".avi", ".mov", ".m4v"}
MOST = 80


def stopped(path, later):
    """mpv keeps one small file per video it was closed in, named after the path. -> (second, when) or (0, 0)"""
    f = later / hashlib.md5(os.fsencode(path)).hexdigest().upper()
    try:
        m = re.search(r"^start=([\d.]+)", f.read_text(errors="replace"), re.M)
        return (float(m.group(1)), f.stat().st_mtime) if m else (0, 0)
    except OSError:
        return 0, 0


def find(folders, later, depth=4):
    out = []
    for top in folders:
        top = os.path.expanduser(top)
        for at, dirs, files in os.walk(top):
            level = os.path.relpath(at, top).count(os.sep) + (at != top)
            dirs[:] = [] if level >= depth else [d for d in dirs if not d.startswith(".")]
            for name in files:
                stem, kind = os.path.splitext(name)
                if kind.lower() not in KINDS or name.startswith("."):
                    continue
                path = os.path.join(at, name)
                try:
                    made = os.stat(path).st_mtime
                except OSError:
                    continue
                second, when = stopped(path, later)
                out.append((when, made, {"path": path, "name": stem, "folder": os.path.basename(at), "at": second}))
    out.sort(key=lambda v: v[:2], reverse=True)
    return [v[2] for v in out[:MOST]]


if __name__ == "__main__":
    state = os.environ.get("XDG_STATE_HOME") or os.path.expanduser("~/.local/state")
    json.dump(find(sys.argv[1:], pathlib.Path(state) / "mpv/watch_later"), sys.stdout)
