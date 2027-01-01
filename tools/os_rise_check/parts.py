"""The parts of OS Rise that are repos of their own (parts.json). OS Rise holds a copy of one version of each, taken from GitHub."""
import hashlib
import json
import pathlib
import shutil
import subprocess


def load(root):
    f = pathlib.Path(root) / "parts.json"
    return json.loads(f.read_text()) if f.exists() else {}


def sha(root, files):
    """One number for everything in these files and folders: names, contents and whether they can be run."""
    h = hashlib.sha256()
    for f in sorted(files):
        p = pathlib.Path(root) / f
        for q in sorted(x for x in ([p] if p.is_file() else p.rglob("*")) if x.is_file() and "__pycache__" not in x.parts):
            h.update(f"{q.relative_to(root)}\0{q.stat().st_mode & 0o100}\0{hashlib.sha256(q.read_bytes()).hexdigest()}\n".encode())
    return h.hexdigest()


def edited(root):
    """Parts that were changed here instead of in their own folder: the next update would throw the change away."""
    return [f"PARTS {n}: its files were changed inside OS Rise; change them in projects/{n}, push, then run tools/update"
            for n, p in load(root).items() if p["hash"] and p["hash"] != sha(root, p["files"].values())]


def copy(src, dst):
    if dst.is_dir():
        shutil.rmtree(dst)
    dst.parent.mkdir(parents=True, exist_ok=True)
    if src.is_dir():
        shutil.copytree(src, dst, ignore=shutil.ignore_patterns("__pycache__"))
    else:
        shutil.copy(src, dst)


def take(root, name, folder):
    """Puts the newest version on GitHub in place. -> its short id, or "" when OS Rise has it already."""
    root, folder, parts = pathlib.Path(root), pathlib.Path(folder), load(root)
    p = parts[name]
    subprocess.run(["git", "clone", "-q", "--depth", "1", "--branch", "main", p["url"], str(folder)], check=True)
    rev = subprocess.run(["git", "-C", str(folder), "rev-parse", "HEAD"], check=True, capture_output=True, text=True).stdout.strip()
    if rev == p["rev"]:
        return ""
    missing = [s for s in p["files"] if not (folder / s).exists()]
    if missing:
        raise SystemExit(f"{name}: {', '.join(missing)} is gone; if it moved, say so in parts.json")
    for s, d in p["files"].items():
        copy(folder / s, root / d)
    p.update(rev=rev, hash=sha(root, p["files"].values()))
    (root / "parts.json").write_text(json.dumps(parts, indent=1) + "\n")
    return rev[:7]
