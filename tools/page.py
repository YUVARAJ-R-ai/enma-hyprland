"""Writes the gallery's README from the files that are there: page.py GALLERY_FOLDER. Fails if a picture is not on the page."""
import pathlib
import re
import sys

out = pathlib.Path(sys.argv[1])
NAMES = {"ink": ["Ink", "Shinobi", "System", "Realm"], "ironman": ["Iron Man", "Tony", "Comic"], "loki": ["Loki", "Loki"], "onepiece": ["One Piece", "Ace", "Wanted"],
         "sekiro": ["Sekiro", "Temple", "Shadow"], "spiderman": ["Spider-Man", "Spider-Man"], "thrones": ["Game of Thrones", "Snow", "Battle"]}
CHANGE = {"ink": "ink washes the old picture out", "ironman": "it is put together piece by piece", "loki": "the lines are drawn first", "onepiece": "a wave rolls over it",
          "sekiro": "a blade cuts it", "spiderman": "a web spins over it", "thrones": "the old picture burns away"}
have = {p.stem for p in (out / "screenshots").glob("*.webp")}
used = set()


def pic(name, alt):
    used.add(name)
    assert name in have, name
    return f"[![{alt}](screenshots/small/{name}.webp)](screenshots/{name}.webp)"


def film(name, alt, small=True):
    shown.add(name)
    for end in ("-small" if small else "", "-full"):
        assert (out / f"films/{name}{end}.avif").exists(), name + end
    return f"[![{alt}](films/{name}{'-small' if small else ''}.avif)](films/{name}-full.avif?raw=true)"


shown = set()


def table(cells):
    """Two columns; every cell is (picture, words)."""
    rows = ["| | |", "|---|---|"]
    for i in range(0, len(cells), 2):
        pair = cells[i:i + 2] + [("", "")] * (2 - len(cells[i:i + 2]))
        rows.append("| " + " | ".join(f"{p}<br>{w}" if p else "" for p, w in pair) + " |")
    return "\n".join(rows) + "\n"


md = ["""# Enma: the gallery

Every theme, menu and lock screen of [Enma](https://github.com/YUVARAJ-R-ai/enma-hyprland), photographed on the running desktop at 1920x1200. Click a picture or film for its full size. The songs, tasks, agents, keys, disks and quests in them are made up.

- [Worlds](#worlds): every wallpaper, dark and light
- [Hold Super](#hold-super)
- [The dock](#the-dock)
- [Menus](#menus)
- [Settings](#settings)
- [Small messages](#small-messages)
- [Music](#music)
- [Lock screen](#lock-screen)
- **[The films](FILMS.md)**: every dock opening, every wallpaper change, every lock screen
- [Get the wallpapers](#get-the-wallpapers)

""", film("dock-ironman", "The dock puts itself together", False) + "\n", """## Worlds

A world changes the wallpaper, dock, menus, windows, terminal and icons together. Each has its own dock and its own way in.
"""]
for w, (title, *pictures) in NAMES.items():
    md.append(f"### {title}\n")
    cells = []
    for n, p in enumerate(pictures, 1):
        for m in ("dark", "light"):
            cells += [(pic(f"world-{w}-{n}-{m}", f"{title}, {p}, {m}"), f"{p}, {m}"), (pic(f"world-{w}-{n}-{m}-dock", f"{title}, {p}, {m}, dock open"), f"{p}, {m}, with the dock open")]
    cells.append((pic("windows-" + w, title + " with windows"), "With windows open"))
    md.append(table(cells))
md.append("## Hold Super\n\nHold the Windows key and this appears: the time, battery, memory, what your AI agents are doing and your apps. Let go and it leaves.\n\n" + film("hold-super", "Holding Super", False) + "\n")
md.append(table([(pic("cockpit-" + w, "Hold Super, " + n[0]), n[0]) for w, n in NAMES.items()]))
md.append("## The dock\n\nThe Home page is under [Worlds](#worlds). These are the others.\n")
md.append(table([(pic("dock-music-and-video", "Music and video"), "Music and video"), (pic("dock-desktops", "Desktops"), "Desktops: drag a window to another one"), (pic("dock-computer", "Computer"), "Computer"),
                 (pic("dock-helper", "Helper"), "Helper, a small AI on your own computer"), (pic("dock-search", "Search"), "Search"),
                 (pic("overview-table", "Overview as a table"), "The desktops as a table"), (pic("overview-flat", "Overview, flat"), "The desktops, flat")]))
md.append("## Menus\n")
md.append(table([(pic("menu-" + k, v), v) for k, v in {"apps": "All apps", "apps-prompt": "Apps and search as one line", "quick-settings": "Quick settings", "notifications": "Notifications", "agents": "AI agents", "hunter": "Quests",
                                                     "keys": "Keys and passwords of programs", "storage": "Storage", "computer-health": "System", "phone": "Phone", "projector": "Screens"}.items()]))
md.append("## Settings\n\nEverything can be changed here, and it applies at once.\n")
md.append(table([(pic("settings-" + k, v), v) for k, v in {"worlds": "Worlds", "apps": "Apps", "windows": "Windows", "dock-and-panels": "Dock and panels", "sound-and-microphone": "Sound and microphone", "screens-and-projector": "Screens and projector",
                                                         "music-and-video": "Music and video", "notifications": "Notifications", "agents-and-quests": "Agents and quests", "lock-phone-and-keys": "Lock, phone and keys", "computer": "Computer"}.items()]))
md.append("## Small messages\n\nThey grow out of the dock and leave by themselves.\n")
md.append(table([(pic("popup-" + k, v), v) for k, v in {"notification": "A message", "volume": "Volume", "agent-asks": "An AI agent asks before it acts", "agent-question": "An agent waits for an answer",
                                                      "projector": "A projector was plugged in", "stop-agents": "Super+Escape stops all agents"}.items()]))
md.append("## Music\n\nThe full-screen player moves with the song, differently in each world.\n")
md.append(table([(pic("music-" + w, "Music, " + n[0]), n[0]) for w, n in NAMES.items()]))
md.append("## Lock screen\n\nIt reacts while you type. Tab changes the design. It has a [repo of its own](https://github.com/YUVARAJ-R-ai/hyprland-horror-lockscreen).\n")
LOCK = {"corridor": "The corridor", "thing": "The thing", "eye": "The eye", "horizon": "The horizon", "stare": "The stare", "signal": "The signal", "cell": "The cell"}
md.append(table([(pic("lock-" + k, v), v) for k, v in {**LOCK, "painted": "Painted", "scene": "3D scene"}.items()]))
md.append("""## Get the wallpapers

- [`originals/`](originals): the pictures as they were found.
- [`worlds/`](worlds): the finished worlds, 1920x1200, dark and light, with their depth maps, fonts and colours. Ink is already in Enma.

To use the worlds in Enma or in the [dock](https://github.com/YUVARAJ-R-ai/hyprland-animated-dock):

```bash
git clone --depth 1 --filter=blob:none --sparse --branch gallery https://github.com/YUVARAJ-R-ai/enma-hyprland enma-gallery
git -C enma-gallery sparse-checkout set worlds
mkdir -p ~/.local/share/os-rise && cp -r enma-gallery/worlds ~/.local/share/os-rise/
```

If you already have worlds of your own, copy only the folders you want, and add their names to `index.json`.

## Whose pictures these are

The wallpapers, except those of Ink, were found on Pinterest. Several look AI-made, one is a scene from the series, and two carry a mark ("ARTVERSE" on Spider-Man, "The Shadows" on Sekiro); more about their makers isn't known. They show characters that belong to their owners. This is fan work: nobody there approved it or has anything to do with it, and the **MIT licence** of Enma does not cover those wallpapers. Is one yours? [Open an issue](https://github.com/YUVARAJ-R-ai/enma-hyprland/issues) and it gets your name or goes away. The licence doesn't cover the parts of the screenshots and films that show them either.

The fonts in `worlds/` are under the SIL Open Font License, which is written inside each font file.
""")
(out / "README.md").write_text("\n".join(md))
missing = have - used
assert not missing, f"not on the page: {sorted(missing)}"
films = ["# Enma: the films\n\nFilmed on the running desktop at 60 frames a second. Click one for its full size. [Back to the gallery](README.md)\n", "## The dock opens\n", table([(film("dock-" + w, n[0]), n[0]) for w, n in NAMES.items()]),
         "## The wallpaper changes\n", table([(film("change-" + w, n[0]), f"{n[0]}: {CHANGE[w]}") for w, n in NAMES.items()]),
         "## Hold Super, and the music screen\n", table([(film("hold-super", "Hold Super"), "Hold Super"), (film("music", "Music"), "Music, in the world Game of Thrones")]),
         "## The lock screen\n\nTyping a password, and the way it opens.\n", table([(film("lock-" + k, v), v) for k, v in LOCK.items()]),
         "> **Warning:** the [film of a wrong password](films/wrong-password-full.avif?raw=true) has a sudden scare and flashing pictures. It isn't shown here.\n"]
(out / "FILMS.md").write_text("\n".join(films))
missing = {p.stem.removesuffix("-full") for p in (out / "films").glob("*.avif") if p.stem.endswith("-full")} - shown - {"wrong-password"}
assert not missing, missing
md += films
links = re.findall(r"\((screenshots/[^)]+|films/[^)?]+)[)?]", "\n".join(md))
assert all((out / x).exists() for x in links)
print(len(have), "pictures,", len(list((out / "films").glob("*.avif"))), "films")
