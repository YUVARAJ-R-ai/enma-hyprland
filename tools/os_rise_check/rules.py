"""OS Rise design rules R1-R8 (spec section 4.1a).

Line/regex based on purpose: no QML parser dependency.
shortcut: regexes can miss creative violations (e.g. colours built from strings);
upgrade to qmllint plugins if that ever bites.
"""

import json
import pathlib
import re
from collections import namedtuple

from .worlds import check_world

Violation = namedtuple("Violation", "rule path line message")

FIXED_COLOURS = re.compile(r"#(c8321f|4cc3ff)\b", re.I)
ANY_HEX = re.compile(r"[\"']#[0-9a-fA-F]{3,8}[\"']")
IMPORT = re.compile(r'^\s*\.?import\s+"([^"]+)"')
DOTTED = re.compile(r"^\s*import\s+qs\.(modules|services|core)\b(?:\.(\w+))?")  # qs.modules.<id>
REL_QML = re.compile(r"[\"'](\.\./[^\"']+\.qml)[\"']")  # Loader/createComponent paths
EXCEPTION = re.compile(r"rule-exception:\s*(R\d)")
LAYOUT_PROPS = r"(width|height|implicitWidth|implicitHeight)"
OPTION_TYPES = {"bool", "int", "string", "enum", "list"}
SHELL_ROOT_ALLOWED = {"ShellRoot", "Variants", "Repeater", "ModuleHost", "CoreIpc", "Scope"}
MOTION_MIN, MOTION_MAX = 150, 600


def _strip_comment(line, marker="//"):
    """Drop a trailing comment; keep rule-exception markers visible to callers."""
    i = line.find(marker)
    while i != -1:
        if i == 0 or line[i - 1] in " \t":
            return line[:i]
        i = line.find(marker, i + 1)
    return line


def _files(base, exts, exclude=()):
    if not base.is_dir():
        return []
    out = []
    for p in sorted(base.rglob("*")):
        if p.is_file() and p.suffix in exts and not any(ex in p.parents for ex in exclude):
            out.append(p)
    return out


class _Ctx:
    def __init__(self, root):
        self.root = pathlib.Path(root)
        self.shell = self.root / "shell"
        self.nix = self.root / "nix"
        self.tools = self.root / "tools"
        tests = self.shell / "tests"
        # Style rules (R1, R3-R7) skip shell/tests: fixtures hold literals on purpose.
        self.code = _files(self.shell, {".qml", ".js"}, exclude=(tests,))
        self.nixfiles = _files(self.nix, {".nix"}, exclude=(self.nix / "diffs",))
        self.out = []

    def rel(self, p):
        return str(p.relative_to(self.root))

    def add(self, rule, path, line, msg):
        self.out.append(Violation(rule, self.rel(path), line, msg))

    def lines(self, path, marker="//"):
        """Yield (lineno, code, excepted_rules) with comments stripped."""
        raw = path.read_text(errors="replace").splitlines()
        prev_exc = set()
        for n, line in enumerate(raw, 1):
            exc = set(EXCEPTION.findall(line))
            yield n, _strip_comment(line, marker), prev_exc
            if line.strip():
                prev_exc = exc

    def layer(self, path):
        try:
            parts = path.resolve().relative_to(self.shell.resolve()).parts
        except ValueError:
            return None, None
        if len(parts) >= 2 and parts[0] in ("modules", "services"):
            return parts[0], parts[1]
        if parts and parts[0] == "core":
            return "core", None
        return "root", None


def r1_boundaries(c):
    for f in c.code:
        layer, name = c.layer(f)
        for n, line, _ in c.lines(f):
            targets = []  # ((layer, name), as written)
            m = IMPORT.match(line)
            if m and "://" not in m.group(1):
                target = c.layer(f.parent / m.group(1))
                targets.append((target, m.group(1)))
                # Modules load from file:// URLs: a relative QML import gives them private singletons.
                if layer == "modules" and target[0] in ("core", "services") and not m.group(1).endswith(".js"):
                    c.add("R1", f, n, f"use `import qs.{target[0]}{'.' + target[1] if target[1] else ''}`, not {m.group(1)}")
            d = DOTTED.match(line)
            if d:
                targets.append(((d.group(1), d.group(2) if d.group(1) != "core" else None), d.group(0).strip()))
            if layer == "modules":
                targets += [(c.layer(f.parent / r), r) for r in REL_QML.findall(line)]
            for (tlayer, tname), what in targets:
                bad = (
                    (layer == "modules" and tlayer == "modules" and tname != name)
                    or (layer == "services" and tlayer == "modules")
                    or (layer == "core" and tlayer in ("modules", "services"))
                )
                if bad:
                    c.add("R1", f, n, f"{layer} may not use {tlayer}: {what}")


def r1_type_names(c):
    """A module's own Label.qml loses to core's Label once it imports qs.core, silently."""
    qmldir = c.shell / "core/qmldir"
    core = {w[1] if w[0] == "singleton" else w[0] for w in (l.split() for l in qmldir.read_text().splitlines()) if len(w) > 2} if qmldir.is_file() else set()
    for f in c.code:
        if c.layer(f)[0] == "modules" and f.suffix == ".qml" and f.stem in core:
            c.add("R1", f, 0, f"{f.stem} is also a core type; core's would be used instead: rename this file")


def _check_manifest(c, d):
    mf = d / "module.json"
    if not mf.is_file():
        c.add("R2", d, 0, "missing module.json")
        return
    try:
        m = json.loads(mf.read_text())
    except ValueError as e:
        c.add("R2", mf, 0, f"invalid JSON: {e}")
        return
    errs = []
    if m.get("id") != d.name:
        errs.append(f"id {m.get('id')!r} != folder {d.name!r}")
    if m.get("kind") not in ("surface", "service"):
        errs.append("kind must be surface|service")
    variants = m.get("variants")
    if not isinstance(variants, dict) or not variants:
        errs.append("variants must be a non-empty object")
        variants = {}
    for vname, vfile in variants.items():
        if not (d / str(vfile)).is_file():
            errs.append(f"variant {vname}: {vfile} not found")
    if m.get("default") not in variants:
        errs.append(f"default {m.get('default')!r} is not a variant")
    if not isinstance(m.get("preload"), bool):
        errs.append("preload must be a bool")
    opts = m.get("options", {})
    if not isinstance(opts, dict):
        errs.append("options must be an object")
        opts = {}
    for key, o in opts.items():
        if not isinstance(o, dict) or o.get("type") not in OPTION_TYPES:
            errs.append(f"option {key}: type must be one of {sorted(OPTION_TYPES)}")
            continue
        if "default" not in o:
            errs.append(f"option {key}: missing default")
        if o["type"] == "enum" and not o.get("choices"):
            errs.append(f"option {key}: enum needs choices")
    for e in errs:
        c.add("R2", mf, 0, e)


def r2_manifests(c):
    mods = c.shell / "modules"
    if not mods.is_dir():
        return
    dirs = sorted(p for p in mods.iterdir() if p.is_dir())
    for d in dirs:
        _check_manifest(c, d)
    listing = c.shell / "modules.json"
    want = [d.name for d in dirs]
    try:
        have = json.loads(listing.read_text()) if listing.is_file() else None
    except ValueError:
        have = None
    if have != want:
        c.add("R2", listing, 0, f"modules.json must be {want}")


def r3_host_only(c):
    f = c.shell / "shell.qml"
    if not f.is_file():
        return
    code_lines = []
    for n, line, _ in c.lines(f):
        code_lines.append(line)
        m = IMPORT.match(line)
        if m and re.match(r"^(\./)?modules(/|$)", m.group(1)):
            c.add("R3", f, n, f"shell.qml may not import modules directly: {m.group(1)}")
        if re.search(r"\bcreateComponent\b|\bcreateObject\s*\(|\bcreateQmlObject\b", line):
            c.add("R3", f, n, "shell.qml creates objects directly; use ModuleHost")
    code = "\n".join(code_lines)
    # Whole text, so a type whose { sits on the next line is still seen.
    for m in re.finditer(r"\b([A-Z]\w*)\s*\{", code):
        if m.group(1) not in SHELL_ROOT_ALLOWED:
            c.add("R3", f, code[: m.start()].count("\n") + 1, f"shell.qml creates {m.group(1)} directly; use ModuleHost")


def r4_no_loops(c):
    for f in c.code:
        depth, timer = 0, None  # timer = (start_depth, lineno, excepted)
        for n, line, exc in c.lines(f):
            if "R4" not in exc:
                if "Animation.Infinite" in line or re.search(r"\bloops\s*:\s*-", line):
                    c.add("R4", f, n, "infinite animation")
                if re.search(r"\bFrameAnimation\b", line):
                    c.add("R4", f, n, "FrameAnimation redraws every frame")
                # shortcut: same-line handlers only; a multi-line handler body is not followed.
                if re.search(r"\bon(Finished|Stopped)\s*:.*\b(restart|start)\s*\(", line):
                    c.add("R4", f, n, "animation restarts itself when it ends")
            tm = re.search(r"\bTimer\s*\{", line) if timer is None else None
            if tm:
                start = depth + line[: tm.start()].count("{") - line[: tm.start()].count("}")
                timer = [start, n, "R4" in exc, False]
            if timer is not None:
                # only direct properties of the Timer: depth start+1
                pre = depth + line[: line.find("repeat")].count("{") - line[: line.find("repeat")].count("}")
                if re.search(r"\brepeat\s*:\s*true\b", line) and pre == timer[0] + 1:
                    timer[3] = True
            depth += line.count("{") - line.count("}")
            if timer is not None and depth <= timer[0]:
                if timer[3] and not timer[2]:
                    c.add("R4", f, timer[1], "repeating Timer")
                timer = None
    for f in c.nixfiles:
        for n, line, exc in c.lines(f, marker="#"):
            if "R4" not in exc and re.search(r",\s*loop\b", line):
                c.add("R4", f, n, "Hyprland loop animation")


def r5_colours(c):
    theme = c.shell / "core" / "Theme.qml"
    for f in c.code:
        if f == theme:
            continue
        layer, _ = c.layer(f)
        for n, line, exc in c.lines(f):
            if "R5" in exc:
                continue
            if FIXED_COLOURS.search(line):
                c.add("R5", f, n, "fixed colour outside core/Theme.qml; use Theme.you / Theme.agent")
            elif layer in ("modules", "services") and ANY_HEX.search(line):
                c.add("R5", f, n, "hard-coded colour; use a Theme token")


def r5_worlds(c):
    """Every built-in world and recipe keeps the colour meanings and stays readable."""
    files = sorted((c.shell / "worlds").glob("*/world.json")) + sorted((c.tools / "worlds" / "recipes").glob("*.json"))
    for f in files:
        try:
            errs = check_world(json.loads(f.read_text()))
        except ValueError as e:
            errs = [f"invalid JSON: {e}"]
        for e in errs:
            c.add("R5", f, 0, e)


def r6_layout_anim(c):
    pats = [
        (re.compile(rf"\bBehavior\s+on\s+(?:{LAYOUT_PROPS}\b|anchors\.)"), "Behavior on layout property"),
        (re.compile(rf"\b\w*Animation\s+on\s+(?:{LAYOUT_PROPS}\b|anchors\.)"), "animating layout property"),
        (re.compile(rf'\bproperty\s*:\s*"{LAYOUT_PROPS}"'), "animating layout property"),
        (re.compile(rf'\bproperties\s*:\s*"[^"]*\b{LAYOUT_PROPS}\b'), "animating layout property"),
        (re.compile(r"\bAnchorAnimation\b"), "anchor animation"),
    ]
    for f in c.code:
        for n, line, exc in c.lines(f):
            if "R6" in exc:
                continue
            for p, msg in pats:
                if p.search(line):
                    c.add("R6", f, n, msg)
                    break


def r7_timing(c):
    theme = c.shell / "core" / "Theme.qml"
    for f in c.code:
        layer, _ = c.layer(f)
        if layer not in ("modules", "services"):
            continue
        for n, line, exc in c.lines(f):
            if "R7" not in exc and re.search(r"\bduration\s*:\s*\d", line):
                c.add("R7", f, n, "literal duration; use Theme.motion.*")
    if theme.is_file():
        text = theme.read_text()
        m = re.search(r"\bmotion\s*:\s*\(?\s*\{([^}]*)\}", text)
        if m:
            start = text[: m.start(1)].count("\n") + 1
            for i, seg in enumerate(m.group(1).split("\n")):
                for key, val in re.findall(r"(\w+)\s*:\s*(\d+)", seg):
                    if not MOTION_MIN <= int(val) <= MOTION_MAX:
                        c.add("R7", theme, start + i, f"motion.{key}={val} outside {MOTION_MIN}-{MOTION_MAX} ms")


def r8_no_input(c):
    pat = re.compile(r"/dev/input|\bevdev\b|\blibinput\b", re.I)
    skip = (c.tools / "os_rise_check", c.tools / "tests")
    files = _files(c.shell, {".qml", ".js", ".json"}) + _files(c.nix, {".nix"}, exclude=(c.nix / "diffs",))
    files += [p for p in _files(c.tools, {".py", ".sh", ""}, exclude=skip)]
    for f in files:
        for n, line in enumerate(f.read_text(errors="replace").splitlines(), 1):
            if pat.search(line):
                c.add("R8", f, n, "input-device access is forbidden (no keystroke reading)")


ALL = (r1_boundaries, r1_type_names, r2_manifests, r3_host_only, r4_no_loops, r5_colours, r5_worlds, r6_layout_anim, r7_timing, r8_no_input)


def check(root):
    c = _Ctx(root)
    for rule in ALL:
        rule(c)
    return c.out
