#!/usr/bin/env python3
"""Storehouse (spec 5.10): what's eating space, and cleanups that always ask first. Stdlib only.

  storehouse.py drives               every drive and partition, also the ones that aren't open
  storehouse.py tree <folder>        what fills it, as measured last time (instant)
  storehouse.py measure <folder>     measures it now, three levels deep, and remembers the result
  storehouse.py scan                 what can be freed, by category
  storehouse.py clean <action>       dry run: what it would free, deletes nothing
  storehouse.py clean <action> --yes do it

Actions (anything else is refused):
  cache-all         every cache that is safe to lose and not in use (KEEP stays)
  cache:<name>      a direct child of ~/.cache (never a symlink), not while a program uses it
  trash:<drive>     the trash of a mounted drive
  bin:<drive>       the Windows recycle bin of a mounted drive
  build:<path>      node_modules / .venv / target / __pycache__ inside an inactive project under a root, made by a
                    tool and without files kept in git
  trash-empty       empty ~/.local/share/Trash
  trash-file:<path> move one file under $HOME to the trash (gio)
  docker-prune      docker image prune -f (never containers or volumes)
  nix-gc:<keep>     returns the sudo command for a terminal; never runs as root itself
"""

from concurrent.futures import ThreadPoolExecutor, as_completed
import glob
import hashlib
import json
import os
import pathlib
import re
import shutil
import subprocess
import sys
import time

HOME = pathlib.Path(os.environ.get("HOME", "~")).expanduser()
CACHE = pathlib.Path(os.environ.get("XDG_CACHE_HOME") or HOME / ".cache")
TRASH = HOME / ".local/share/Trash"
# Resolved, each once: ~/Drive1 and /mnt/drive1 are the same place, and everything in it would be listed twice.
ROOTS = list(dict.fromkeys(pathlib.Path(p).resolve() for p in os.environ.get("OS_RISE_PROJECT_ROOTS", str(HOME / "Drive1/projects")).split(":") if p))
BUILD_NAMES = {"node_modules", ".venv", "venv", "target", "__pycache__", ".next", "dist-newstyle"}
INACTIVE_DAYS = 30
# In ~/.cache, but not just a cache: never part of "clear all".
KEEP = {"os-rise": "OS Rise's own pictures and measurements", "cliphist": "your clipboard history",
        "pypoetry": "Python project environments", "huggingface": "AI models, a big download",
        "torch": "AI models, a big download", "whisper": "AI models, a big download",
        "ms-playwright": "browsers for testing, a big download", "ms-playwright-go": "browsers for testing, a big download"}
SMALL = 20_000_000   # smaller things are summed up as "smaller files"
MEASURED = CACHE / "os-rise/storage"


def out(obj, code=0):
    print(json.dumps(obj))
    sys.exit(code)


def size(p):
    """Bytes under p, never following symlinks."""
    p = pathlib.Path(p)
    try:
        if p.is_symlink() or p.is_file():
            return p.lstat().st_size
    except OSError:
        return 0
    total = 0
    for dirpath, dirnames, filenames in os.walk(p, followlinks=False):
        for f in filenames:
            try:
                total += os.lstat(os.path.join(dirpath, f)).st_size
            except OSError:
                pass
    return total


def run(cmd, timeout=20):
    try:
        return subprocess.run(cmd, capture_output=True, text=True, timeout=timeout).stdout
    except (OSError, subprocess.TimeoutExpired):
        return ""


def plain(where):
    """A mount point as /proc writes it (a space is \\040) -> its real name."""
    return re.sub(r"\\([0-7]{3})", lambda m: chr(int(m[1], 8)), where)


def mounted():
    """{device: [mount points]} for real drives."""
    found = {}
    for line in open("/proc/self/mounts"):
        dev, where = line.split()[:2]
        if dev.startswith("/dev/"):
            found.setdefault(os.path.realpath(dev), []).append(plain(where))
    return found


def drives():
    try:
        disks = json.loads(run(["lsblk", "-J", "-b", "-o", "NAME,SIZE,TYPE,FSTYPE,LABEL,PARTTYPENAME,MODEL"]))["blockdevices"]
    except (ValueError, KeyError):
        disks = []
    swaps = {}
    try:
        for line in open("/proc/swaps").read().splitlines()[1:]:
            w = line.split()
            swaps[os.path.realpath(w[0])] = int(w[3]) * 1024
    except (OSError, ValueError, IndexError):
        pass
    mounts, rows = mounted(), []
    for disk in disks:
        if disk["name"].startswith(("zram", "loop", "ram")):
            continue
        for part in disk.get("children") or [disk]:
            dev = "/dev/" + part["name"]
            where = sorted(mounts.get(dev, []), key=lambda m: (m != "/", len(m)))
            row = {"dev": dev, "disk": (disk.get("model") or disk["name"]).strip(), "size": int(part["size"]), "used": 0, "avail": 0,
                   "mount": where[0] if where else "", "fs": part.get("fstype") or ""}
            kind, label = part.get("parttypename") or "", part.get("label") or ""
            if where:
                try:
                    s = os.statvfs(where[0])
                except OSError:
                    continue
                row.update(size=s.f_blocks * s.f_frsize, used=(s.f_blocks - s.f_bfree) * s.f_frsize, avail=s.f_bavail * s.f_frsize)
                row["name"] = {"/": "NixOS", "/nix": "NixOS", "/boot": "Boot", "/boot/efi": "Boot"}.get(where[0]) or label or pathlib.Path(where[0]).name.capitalize()
                row["state"] = "open"
            elif dev in swaps:
                row.update(name="Swap", used=swaps[dev], avail=row["size"] - swaps[dev], state="swap")
            else:
                big = row["size"] > 20 << 30
                row.update(name=label or ("Windows" if big and ("Microsoft" in kind or row["fs"] in ("ntfs", "BitLocker", "")) else kind or "System partition"), state="closed")
            rows.append(row)
    out({"drives": rows})


def measured_file(folder):
    return MEASURED / (re.sub(r"[^\w.-]+", "_", str(folder)).strip("_")[:80] + "-" + hashlib.sha1(str(folder).encode()).hexdigest()[:8] + ".json")


def folder_arg(arg):
    p = pathlib.Path(os.path.abspath(arg))
    if not p.is_dir() or p.is_symlink():
        out({"error": f"not a folder: {arg}"}, 1)
    return p


def tree(arg):
    p = folder_arg(arg)
    try:
        out(json.loads(measured_file(p).read_text()))
    except (OSError, ValueError):
        out({"folder": str(p), "at": 0, "total": 0, "rows": []})


def measure(arg):
    """du at the lowest priority, on this drive only. Rows: [path, bytes, is a folder], biggest first."""
    p = folder_arg(arg)
    cmd = ["du", "-x", "-a", "-B1", "--max-depth=3", "-0", str(p)]
    if shutil.which("ionice"):
        cmd = ["ionice", "-c3", *cmd]
    try:
        r = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, preexec_fn=lambda: os.nice(19))
    except OSError as e:
        out({"error": str(e)}, 1)
    total, rows = 0, []
    for line in r.stdout.split(b"\0"):
        n, _, name = line.partition(b"\t")
        if not name:
            continue
        name, n = name.decode(errors="replace"), int(n)
        if name == str(p):
            total = n
        elif n >= SMALL:
            rows.append([name, n, os.path.isdir(name) and not os.path.islink(name)])
    rows.sort(key=lambda x: -x[1])
    result = {"folder": str(p), "at": int(time.time() * 1000), "total": total, "rows": rows}
    try:
        MEASURED.mkdir(parents=True, exist_ok=True)
        tmp = measured_file(p).with_suffix(f".{os.getpid()}")
        tmp.write_text(json.dumps(result))
        tmp.replace(measured_file(p))
    except OSError:
        pass   # it is only remembered to be quick next time
    out(result)


def in_use():
    """Names in ~/.cache that a running program has a file open in."""
    base, names = str(CACHE.resolve()) + "/", set()
    for fd in glob.iglob("/proc/[0-9]*/fd/*"):
        try:
            target = os.readlink(fd)
        except OSError:
            continue
        if target.startswith(base):
            names.add(target[len(base):].split("/")[0])
    # Some programs hide their open files, so the names of what runs count too: "chrome" keeps "google-chrome".
    running = set()
    for comm in glob.iglob("/proc/[0-9]*/comm"):
        try:
            running.update(re.split(r"[^a-z0-9]+", pathlib.Path(comm).read_text(errors="replace").strip().lower()))
        except OSError:
            pass
    running = {w for w in running if len(w) > 2}
    return names | {p.name for p in caches() if running & set(re.split(r"[^a-z0-9]+", p.name.lower()))}


def caches():
    if not CACHE.is_dir():
        return []
    return [p for p in CACHE.iterdir() if p.is_dir() and not p.is_symlink()]


def trashes():
    """(action, label, folder) of the trash and the Windows recycle bin on every other open drive."""
    found = []
    for where in sorted({m for ms in mounted().values() for m in ms if m.startswith(("/mnt/", "/media/", "/run/media/"))}):
        name = pathlib.Path(where).name.capitalize()
        for kind, folder, label in (("trash", f".Trash-{os.getuid()}", "Trash on "), ("bin", "$RECYCLE.BIN", "Windows recycle bin on ")):
            p = pathlib.Path(where) / folder
            if os.path.isdir(p) and not os.path.islink(p):
                found.append((f"{kind}:{where}", label + name, p))
    return found


def touched_since(project, cutoff):
    """Was any of the project's own files (build folders and git's excluded) changed after `cutoff`? Stops at the first one."""
    for dirpath, dirnames, filenames in os.walk(project):
        dirnames[:] = [d for d in dirnames if d != ".git" and not (d in BUILD_NAMES and is_build(pathlib.Path(dirpath) / d))]
        for f in filenames:
            try:
                if os.lstat(os.path.join(dirpath, f)).st_mtime > cutoff:
                    return True
            except OSError:
                pass
    return False


def is_build(p):
    """Made by a tool, not just called like that: "target" and "venv" are also names people give to their own folders."""
    if p.name == "target":
        return (p / "CACHEDIR.TAG").is_file() or any((p.parent / f).is_file() for f in ("Cargo.toml", "pom.xml", "build.sbt"))
    if p.name in ("venv", ".venv"):
        return (p / "pyvenv.cfg").is_file()
    return p.name in BUILD_NAMES


def kept_in_git(p):
    """Does git keep files of this folder? Yes as well when git can't say."""
    if not any((d / ".git").exists() for d in p.parents):
        return False
    try:
        r = subprocess.run(["git", "-C", str(p.parent), "ls-files", "--", p.name], capture_output=True, timeout=20)
    except (OSError, subprocess.TimeoutExpired):
        return True
    return r.returncode != 0 or bool(r.stdout)


def removable(p):
    return not p.is_symlink() and p.is_dir() and is_build(p) and not kept_in_git(p)


def builds():
    items, cutoff = [], time.time() - INACTIVE_DAYS * 86400
    for root in ROOTS:
        if not root.is_dir():
            continue
        for project in sorted(p for p in root.iterdir() if p.is_dir() and not p.is_symlink()):
            if touched_since(project, cutoff):
                continue
            for dirpath, dirnames, _ in os.walk(project):
                depth = len(pathlib.Path(dirpath).relative_to(project).parts)
                hits = [d for d in dirnames if d in BUILD_NAMES and removable(pathlib.Path(dirpath) / d)]
                for d in hits:
                    p = pathlib.Path(dirpath) / d
                    items.append({"label": f"{project.name}/{p.relative_to(project)}", "path": str(p), "bytes": size(p), "action": f"build:{p}"})
                dirnames[:] = [d for d in dirnames if d not in hits and d != "node_modules" and not d.startswith(".") and depth < 3]
    return items


def category(cid, label, items, total=None, note=""):
    return {"id": cid, "label": label, "bytes": total if total is not None else sum(i["bytes"] for i in items), "items": items, "note": note}


def scan_caches():
    busy, folders = in_use(), list(caches())
    with ThreadPoolExecutor(4) as pool:   # mostly waiting for the disk
        sizes = list(pool.map(size, folders))
    items = [{"label": p.name, "path": str(p), "bytes": n, "action": f"cache:{p.name}", "note": KEEP.get(p.name, "in use now" if p.name in busy else "")} for p, n in zip(folders, sizes)]
    items = sorted((i for i in items if i["bytes"] > 1_000_000), key=lambda i: -i["bytes"])
    free = sum(i["bytes"] for i in items if not i["note"])
    cat = category("cache", "App caches", items[:20], total=sum(i["bytes"] for i in items), note="Apps build these again by themselves.")
    if free:
        cat["all"] = {"label": "Clear all", "bytes": free, "action": "cache-all"}
    return cat


def scan_trash():
    bins = [("trash-empty", "Trash in your home", TRASH)] if TRASH.is_dir() else []
    bins = [{"label": label, "path": str(p), "bytes": size(p), "action": action} for action, label, p in bins + trashes()]
    return category("trash", "Trash", [i for i in bins if i["bytes"] > 100_000])


def scan_nix():
    gens = glob.glob("/nix/var/nix/profiles/system-*-link")
    return category("nix", "Old system versions", [{"label": f"{len(gens)} system versions, and programs nothing uses any more", "bytes": 0, "action": "nix-gc:5"}] if gens else [],
                    note="Keeps the newest 5 versions, so you can still go back.")


def scan_docker():
    docker = []
    for line in run(["docker", "system", "df", "--format", "{{json .}}"]).splitlines():
        try:
            d = json.loads(line)
            docker.append({"label": f"{d.get('Type')}: {d.get('Size')} ({d.get('Reclaimable')} reclaimable)", "bytes": 0, "action": "docker-prune" if d.get("Type") == "Images" else ""})
        except ValueError:
            pass
    return category("docker", "Docker", docker, note="Frees image layers nothing uses. Containers and volumes stay: they may hold your databases." if docker else "")


def scan_builds():
    return category("builds", "Build folders of projects you have not touched for a month", sorted((i for i in builds() if i["bytes"] > 1_000_000), key=lambda i: -i["bytes"]))


def scan_downloads():
    dl = HOME / "Downloads"
    big = []
    if dl.is_dir():
        files = [(size(p), p) for p in dl.iterdir() if p.is_file() and not p.is_symlink() and not p.name.startswith(".")]
        files = sorted((f for f in files if f[0]), key=lambda f: -f[0])   # 0: empty, or gone since
        big = [{"label": p.name, "path": str(p), "bytes": n, "action": f"trash-file:{p}"} for n, p in files[:10]]
    return category("downloads", "Downloads (largest)", big, total=size(dl) if dl.is_dir() else 0)


def scan_orca():
    orca = []
    try:
        wts = json.loads(run(["orca", "worktree", "list", "--json"]) or "{}").get("result", {}).get("worktrees", [])
        for w in wts:
            if not w.get("isMainWorktree") and not w.get("isActive") and w.get("path"):
                orca.append({"label": ": ".join(x for x in (w.get("repo"), w.get("displayName")) if x), "path": w["path"], "bytes": size(w["path"]), "action": ""})
    except (ValueError, AttributeError):
        pass
    return category("orca", "Old Orca worktrees (remove from Orca)", orca)


def scan_journal():
    return category("journal", "Journal logs", [], total=0, note=run(["journalctl", "--disk-usage"]).strip())


def scan():
    """Prints a line whenever a part is ready, so the panel fills in at once; the last line has done: true."""
    parts = [(scan_caches, "cache", "App caches"), (scan_trash, "trash", "Trash"), (scan_nix, "nix", "Old system versions"), (scan_builds, "builds", "Build folders"),
             (scan_docker, "docker", "Docker"), (scan_downloads, "downloads", "Downloads"), (scan_orca, "orca", "Old Orca worktrees"), (scan_journal, "journal", "Journal logs")]   # the order on screen
    ready = {}
    with ThreadPoolExecutor(len(parts)) as pool:
        jobs = {pool.submit(p[0]): n for n, p in enumerate(parts)}
        for job in as_completed(jobs):
            n = jobs[job]
            try:
                ready[n] = job.result()
            except Exception as e:   # the other parts are still worth showing
                ready[n] = dict(category(parts[n][1], parts[n][2], []), error=f"Could not be checked: {e}")
            print(json.dumps({"scannedAt": int(time.time() * 1000), "categories": [ready[n] for n in sorted(ready)], "done": len(ready) == len(parts)}), flush=True)


def inside(p, base):
    try:
        p.resolve().relative_to(base.resolve())
        return True
    except ValueError:
        return False


def resolve_action(action):
    """-> (paths to delete, command, terminal) or raises ValueError."""
    kind, _, arg = action.partition(":")
    if action == "cache-all":
        busy = in_use()
        return [p for p in caches() if p.name not in KEEP and p.name not in busy], None, None
    if kind in ("trash", "bin"):
        p = next((p for a, _, p in trashes() if a == action), None)
        if not p:
            raise ValueError(f"no such trash: {action}")
        return [c for d in p.iterdir() if d.is_dir() and not d.is_symlink() for c in d.iterdir()], None, None
    if kind == "cache":
        if not arg or "/" in arg or arg in (".", ".."):
            raise ValueError("cache: needs a folder name inside ~/.cache")
        p = CACHE / arg
        if p.is_symlink() or not p.is_dir() or not inside(p, CACHE):
            raise ValueError(f"not a cache folder: {p}")
        if arg in in_use():
            raise ValueError(f"{arg} is in use: close the app first")
        return [p], None, None
    if kind == "build":
        p = pathlib.Path(arg)
        root = next((r for r in ROOTS if inside(p, r)), None)
        if not root or p.name not in BUILD_NAMES or not removable(p):
            raise ValueError(f"not a build folder in a project root: {p}")
        # The list on screen may be older than the last edit.
        if touched_since(root / p.resolve().relative_to(root).parts[0], time.time() - INACTIVE_DAYS * 86400):
            raise ValueError("you worked on this project within the last month, so its build folders stay")
        return [p], None, None
    if kind == "trash-empty":
        return [c for d in ("files", "info") if (TRASH / d).is_dir() for c in (TRASH / d).iterdir()], None, None
    if kind == "trash-file":
        p = pathlib.Path(arg)
        if not p.is_file() or p.is_symlink() or not inside(p, HOME):
            raise ValueError(f"only your own files can go to the trash: {p}")
        return [], ["gio", "trash", str(p)], None
    if kind == "docker-prune":
        return [], ["docker", "image", "prune", "-f"], None
    if kind == "nix-gc":
        if not arg.isdigit() or int(arg) < 1:
            raise ValueError("nix-gc:<generations to keep>, at least 1")
        return [], None, (f"sudo nix-env -p /nix/var/nix/profiles/system --delete-generations +{int(arg)} && "
                          f"sudo nix-collect-garbage && nix-collect-garbage")
    raise ValueError(f"unknown action: {action}")


def clean(action, yes):
    try:
        paths, cmd, terminal = resolve_action(action)
    except ValueError as e:
        out({"error": str(e)}, 1)
    freed = sum(size(p) for p in paths)
    if terminal:
        out({"action": action, "terminal": terminal, "dryRun": not yes})
    if not yes:
        out({"action": action, "bytes": freed, "dryRun": True})
    for p in paths:
        if p.is_dir() and not p.is_symlink():
            shutil.rmtree(p, ignore_errors=True)
        else:
            try:
                p.unlink(missing_ok=True)
            except OSError:
                pass
    left = sum(size(p) for p in paths if p.exists())
    if left and left == freed:
        out({"error": "Nothing could be deleted: no permission, or the drive is read-only"}, 1)
    freed -= left
    if cmd:
        r = subprocess.run(cmd, capture_output=True, text=True)
        if r.returncode != 0:
            out({"error": (r.stderr or r.stdout).strip() or "command failed"}, 1)
    out({"action": action, "bytes": freed, "dryRun": False})


if __name__ == "__main__":
    a = sys.argv[1:]
    if a == ["drives"]:
        drives()
    elif a[:1] in (["tree"], ["measure"]) and len(a) == 2:
        (tree if a[0] == "tree" else measure)(a[1])
    elif a[:1] == ["scan"]:
        scan()
    elif a[:1] == ["clean"] and len(a) in (2, 3):
        clean(a[1], a[2:] == ["--yes"])
    else:
        out({"error": "usage: storehouse.py drives | tree <folder> | measure <folder> | scan | clean <action> [--yes]"}, 2)
