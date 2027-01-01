"""Finds app icons for the drawer. Asking Qt costs seconds of a frozen cockpit at start: it tries every size of every
theme in every one of NixOS's data folders, on the drawing thread. This lists each folder once, in the background.

args: icon names. stdout: {"name": "/path/to/icon"} for the ones found."""
import json
import os
import pathlib
import re
import sys

EXTS = (".png", ".svg", ".xpm")


def theme_name(home):
    for f in (home / ".config/gtk-3.0/settings.ini", home / ".config/gtk-4.0/settings.ini"):
        try:
            m = re.search(r"^\s*gtk-icon-theme-name\s*=\s*(.+?)\s*$", f.read_text(), re.M)
        except OSError:
            continue
        if m:
            return m.group(1)
    return "Papirus-Dark"


def size_rank(folder):
    """Smaller is better: 128 px or a little more, then a drawing, then the largest smaller one."""
    m = re.search(r"(\d+)(?:x\d+)?(@\d+x?)?", folder)
    if not m:
        return 200 if "scalable" in folder else 5000
    px = int(m.group(1))
    return px - 128 if px >= 128 else 1000 - px


def folders(base):
    """Icon folders of one theme, best size first. Both layouts: 64x64/apps and apps/64."""
    out = []
    try:
        level1 = [e for e in os.scandir(base) if e.is_dir()]
    except OSError:
        return []
    for a in level1:
        for b in os.scandir(a.path):
            if b.is_dir() and not (a.is_symlink() and "@" in a.name):
                kind, size = (b.name, a.name) if b.name in ("apps", "categories", "devices", "preferences") else (a.name, b.name)
                if kind in ("apps", "categories", "devices", "preferences") and "symbolic" not in size:
                    out.append((("apps", "preferences", "categories", "devices").index(kind), size_rank(size), b.path))
    return [p for _, _, p in sorted(out)]


def find(names, data_dirs, theme):
    left, found = {n for n in names if n}, {}
    for n in list(left):
        if n.startswith("/") and os.path.isfile(n):
            found[n] = n
    left -= found.keys()

    def look(folder):
        if not left:
            return
        try:
            have = {e.name for e in os.scandir(folder)}
        except OSError:
            return
        for n in list(left):
            stem = n[:-4] if n.endswith(EXTS) else n
            hit = next((stem + e for e in EXTS if stem + e in have), None)
            if hit:
                found[n] = os.path.join(folder, hit)
                left.discard(n)

    roots = [os.path.join(d, "icons") for d in data_dirs]
    others = sorted({e.name for r in roots if os.path.isdir(r) for e in os.scandir(r) if e.is_dir()})
    order = list(dict.fromkeys([theme, theme.split("-")[0], "hicolor"]))
    for t in order:
        for r in roots:
            for f in folders(os.path.join(r, t)):
                look(f)
    for d in data_dirs:
        look(os.path.join(d, "pixmaps"))
        look(os.path.join(d, "icons"))
    for t in others:
        if t not in order:
            for r in roots:
                for f in folders(os.path.join(r, t)):
                    look(f)
    return found


def main():
    home = pathlib.Path.home()
    dirs = [os.environ.get("XDG_DATA_HOME") or str(home / ".local/share")] + (os.environ.get("XDG_DATA_DIRS") or "/usr/local/share:/usr/share").split(":")
    print(json.dumps(find(sys.argv[1:], [d for d in dict.fromkeys(dirs) if d], theme_name(home)), sort_keys=True, separators=(",", ":"), ensure_ascii=False))


if __name__ == "__main__":
    main()
