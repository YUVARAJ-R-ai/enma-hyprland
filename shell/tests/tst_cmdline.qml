import QtQuick
import QtTest
import "../modules/cmdline/cmdline.js" as C

TestCase {
    name: "cmdline"
    function test_parse_intents() {
        compare(C.parse("claude fix the failing test"), { type: "agent", agent: "claude", prompt: "fix the failing test" })
        compare(C.parse("codex  write docs "), { type: "agent", agent: "codex", prompt: "write docs" })
        compare(C.parse("claude").type, "search")                 // no prompt: just a search
        compare(C.parse("lock"), { type: "power", action: "lock" })
        compare(C.parse("restart"), { type: "power", action: "reboot" })
        compare(C.parse("shot"), { type: "shot", mode: "edit", arg: "" })
        compare(C.parse("shot phone"), { type: "shot", mode: "phone", arg: "" })
        compare(C.parse("shot ask what is this error"), { type: "shot", mode: "ask", arg: "what is this error" })
        compare(C.parse("phone screen"), { type: "phone", action: "mirror", arg: "" })
        compare(C.parse("phone send ~/a.pdf"), { type: "phone", action: "send", arg: "~/a.pdf" })
        compare(C.parse("/notes"), { type: "file", q: "notes" })
        compare(C.parse("> token"), { type: "clip", q: "token" })
        compare(C.parse("https://nixos.org"), { type: "url", url: "https://nixos.org" })
        compare(C.parse("  fire "), { type: "search", q: "fire" })
    }
    function test_rank() {
        const items = [{ label: "Firefox" }, { label: "Files" }, { label: "Wi-Fi settings" }, { label: "Spotify" }, { label: "Profile" }]
        compare(C.rank(items, "fi", 10).map(i => i.label), ["Files", "Firefox", "Wi-Fi settings", "Profile"])
        compare(C.rank(items, "sfy", 10).map(i => i.label), ["Spotify"])
        compare(C.rank(items, "", 2).length, 2)
        compare(C.rank(items, "zzz", 10), [])
    }
    function test_settings_items() {
        const m = [{ id: "bar", label: "Bar", options: { clock24h: { type: "bool", default: false, label: "24-hour clock" } } }]
        const s = C.settingsItems(m)
        compare(s.map(i => i.label), ["Bar", "Bar › 24-hour clock"])
        compare(s[1].module, "bar")
    }
    function test_clip_and_files() {
        compare(C.clips("12\thello world\n7\tsecret\n\n"), [{ label: "hello world", id: "12", kind: "clip" }, { label: "secret", id: "7", kind: "clip" }])
        compare(C.files("/home/y/notes.md\n/home/y/a b.txt\n", "/home/y"), [{ label: "notes.md", sub: "~", path: "/home/y/notes.md", kind: "file" }, { label: "a b.txt", sub: "~", path: "/home/y/a b.txt", kind: "file" }])
    }
    function test_rank_prefers_used_and_strict_windows() {
        const items = [{ label: "Code", id: "code" }, { label: "Commander", id: "cmd" }, { label: "Page about c and o and m", kind: "window", strict: true }]
        compare(C.rank(items, "co", 9, { cmd: 3 }).map(i => i.label), ["Commander", "Code"])
        compare(C.rank(items, "page", 9, {}).length, 1)
    }
    function test_state_reads_anything() {
        const none = { counts: {}, pinned: [], hidden: [] }
        compare(C.readState(""), none)
        compare(C.readState("[1"), none)
        compare(C.readState('{"counts":{"a":2,"b":"x"},"pinned":["a",3],"hidden":7}'), { counts: { a: 2 }, pinned: ["a"], hidden: [] })
    }
    function test_state_changes() {
        let s = C.readState("")
        s = C.launched(C.launched(s, "a"), "b"); s = C.launched(s, "b")
        compare(s.counts, { a: 1, b: 2 })
        compare(C.flip(C.flip(s, "pinned", "c"), "pinned", "a").pinned, ["c", "a"])
        compare(C.flip(C.flip(s, "hidden", "c"), "hidden", "c").hidden, [])
        const apps = [{ id: "a" }, { id: "b" }, { id: "c" }, { id: "d" }]
        compare(C.top(apps, C.flip(s, "pinned", "c"), 9).map(a => a.id), ["c", "b", "a"])   // pinned first, then by use
        compare(C.top(apps, C.flip(s, "hidden", "b"), 9).map(a => a.id), ["a"])
    }
    function test_move() {
        // 5 controls in rows of 3, no worlds, 2 used, 7 apps in pages of 2x2
        const g = [{ id: "controls", n: 5, cols: 3 }, { id: "worlds", n: 0, cols: 1 }, { id: "used", n: 2, cols: 4 }, { id: "apps", n: 7, cols: 2, rows: 2 }]
        const at = (zone, i) => ({ zone: zone, i: i })
        compare(C.move(null, "down", g, 0), at("used", 0))
        compare(C.move(at("controls", 1), "down", g, 0), at("controls", 4))
        compare(C.move(at("controls", 2), "down", g, 0), at("controls", 4))      // short last row
        compare(C.move(at("controls", 4), "down", g, 0), at("used", 1))
        compare(C.move(at("used", 1), "down", g, 1), at("apps", 4))              // onto the page being shown
        compare(C.move(at("apps", 4), "up", g, 1), at("used", 1))
        compare(C.move(at("apps", 1), "right", g, 0), at("apps", 4))             // next page, same row
        compare(C.move(at("apps", 4), "left", g, 1), at("apps", 1))
        compare(C.move(at("apps", 3), "right", g, 0), at("apps", 6))
        compare(C.move(at("apps", 2), "down", g, 0), at("apps", 2))
        compare(C.move(at("apps", 6), "right", g, 1), at("apps", 6))
        compare(C.move(at("controls", 0), "up", g, 0), at("controls", 0))
        compare(C.move(at("used", 0), "up", g, 0), at("controls", 3))
    }
    function test_controls_are_complete() {
        const ids = C.CONTROLS.map(c => c.id)
        ;["quick", "center", "menu", "music", "crew", "hunter", "storehouse", "telemetry", "phone", "wartable", "shot", "lock", "sleep", "reboot", "poweroff"].forEach(id => verify(ids.indexOf(id) >= 0, id))
        C.CONTROLS.forEach(c => verify(c.icon && c.label && (c.bus || c.kind !== "control"), c.id))
    }
}
