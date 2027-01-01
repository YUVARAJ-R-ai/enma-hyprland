"""What the helper may know about the owner's work, only when asked.

around.py folders        -> JSON list: folders of the open terminals, the one used last first
around.py git FOLDER     -> a short description of the repository (branch, changes, last commits)
around.py type FILE DIR  -> opens a terminal in DIR with the text of FILE typed in, not run
"""
import json
import os
import re
import subprocess
import sys
import time

ROOM = 6000


def folders(proc="/proc"):
    seen = {}
    for pid in filter(str.isdigit, os.listdir(proc)):
        try:
            if open(f"{proc}/{pid}/comm").read().strip() not in ("zsh", "bash", "fish"):
                continue
            tty, cwd = os.readlink(f"{proc}/{pid}/fd/0"), os.readlink(f"{proc}/{pid}/cwd")
            if tty.startswith("/dev/pts/") and os.path.isdir(cwd):
                seen[cwd] = max(seen.get(cwd, 0), os.stat(tty).st_atime)   # a terminal is "read" when someone types
        except OSError:
            continue
    return sorted(seen, key=seen.get, reverse=True)[:8]


def git(folder):
    def run(*a):
        r = subprocess.run(["git", "-C", folder, "-c", "core.fsmonitor=false", *a], capture_output=True, text=True, errors="replace",
                           timeout=10, env=dict(os.environ, GIT_OPTIONAL_LOCKS="0"))
        return r.stdout.strip() if r.returncode == 0 else ""
    if not run("rev-parse", "--git-dir"):
        return "This folder is not a git repository."
    staged = run("diff", "--cached", "--no-ext-diff", "--no-color", "-U2")
    diff = staged or run("diff", "--no-ext-diff", "--no-color", "-U2")
    parts = [("Status", run("status", "-sb")[:1200]), ("Last commits", run("log", "-5", "--format=%h %s")),
             ("Files changed", run("diff", "--cached", "--stat")[-900:] if staged else run("diff", "--stat")[-900:])]
    text = "\n".join(f"{k}:\n{v}" for k, v in parts if v)
    return text + (f"\n{'Staged' if staged else 'Unstaged'} changes:\n{diff[:max(0, ROOM - len(text))]}" if diff else "")


def type_in(file, folder):
    text = open(file).read()
    os.unlink(file)
    text = re.sub(r"[\x00-\x08\x0b-\x1f\x7f-\x9f]", "", text).rstrip()
    sock = f"unix:{os.environ.get('XDG_RUNTIME_DIR', '/tmp')}/os-rise/type-{os.getpid()}"
    subprocess.Popen(["kitty", "-o", "allow_remote_control=socket-only", "--listen-on", sock, "--directory", folder or os.path.expanduser("~")],
                     start_new_session=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    kitty = ["kitty", "@", "--to", sock]
    for _ in range(50):   # until the shell shows its prompt; a shell that never says so gets the text after 5 seconds
        r = subprocess.run([*kitty, "ls"], capture_output=True, text=True)
        if r.returncode == 0 and '"at_prompt": true' in r.stdout:
            break
        time.sleep(0.1)
    # Bracketed: line breaks stay text, so nothing runs before Enter is pressed.
    return subprocess.run([*kitty, "send-text", "--match", "all", "--bracketed-paste=enable", "--stdin"], input=text, text=True).returncode


def main(a):
    if a[:1] == ["folders"]:
        print(json.dumps(folders()))
    elif a[:1] == ["git"] and len(a) == 2:
        print(git(a[1]))
    elif a[:1] == ["type"] and len(a) == 3:
        return type_in(a[1], a[2])
    else:
        print(__doc__, file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
