pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
import qs.services.orca
import qs.services.phone
import qs.services.hypr
import "../../core/js/power.js" as P
import "cmdline.js" as C

// What the command line and the drawer share: everything that can be found (apps, open windows, worlds, controls,
// settings, files with /, clipboard with >, power, screenshots, the phone, jobs for agents) and how each one runs.
Item {
    id: root

    readonly property string moduleId: "cmdline"
    readonly property var opts: (Settings.module(moduleId) || { options: {} }).options
    property string query: ""
    property int selected: 0
    property bool dryRun: false
    property var fileHits: []
    property var clipItems: []
    property string confirm: ""          // power action waiting for its second press
    property var habits: C.readState("")  // how often apps were opened, pinned and hidden ones
    readonly property var intent: C.parse(query)
    property var apps: []
    // Entries arrive one by one at start: list them once they stop, or the drawer is rebuilt a hundred times.
    readonly property var entries: DesktopEntries.applications.values
    onEntriesChanged: gather.restart()
    Timer {
        id: gather
        interval: 200
        onTriggered: {
            root.list()
            finder.command = [Paths.python, Paths.services + "/apps/icons.py"].concat(root.entries.map(e => e.icon).filter(i => i))
            finder.running = true
        }
    }
    property var icons: ({})             // icon name -> file, kept from last time so the drawer is complete at once
    function list() {
        const next = entries.filter(e => !e.noDisplay)
            .map(e => ({ label: e.name, sub: e.genericName || e.comment || "", keywords: e.keywords || [], kind: "app", id: e.id, icon: icons[e.icon] ? "file://" + icons[e.icon] : "" }))
            .sort((a, b) => a.label.localeCompare(b.label))
        if (JSON.stringify(next) !== JSON.stringify(apps)) apps = next   // a rescan that found nothing new changes nothing
    }
    Process {
        id: finder
        stdout: StdioCollector {
            onStreamFinished: {
                if (!text.trim() || text.trim() === JSON.stringify(root.icons)) return
                try { root.icons = JSON.parse(text) } catch (e) { return }
                iconFile.setText(JSON.stringify(root.icons))
                root.list()
            }
        }
    }
    FileView {
        id: iconFile
        path: Paths.cache + "/icons.json"
        blockLoading: true
        atomicWrites: true
        printErrors: false
    }
    readonly property var windows: Hypr.workspaces.reduce((all, w) => all.concat(w.toplevels.values.map(t => ({ label: t.title || "Window", sub: "Open window, desktop " + w.id, kind: "window", strict: true, address: t.address }))), [])
    readonly property var worlds: Worlds.ids.map(id => ({ label: Worlds.worlds[id].name, sub: id === Worlds.target ? "World, on now" : "World", kind: "world", id: id, keywords: ["world", "theme"] }))
    readonly property var powerItems: P.ITEMS
        .map(p => ({ label: p[1], sub: "Power", kind: "power", action: p[0] }))
    readonly property var results: compute()
    // Shown while the prompt is empty: what it can do. Picking one types its prefix.
    readonly property var hints: [
        { label: "Open an app", sub: "just type its name", glyph: "開", fill: "" },
        { label: "Send an agent", sub: "claude fix the failing test", glyph: "命", fill: (opts.agent || "claude") + " " },
        { label: "Find a file", sub: "/notes.pdf", glyph: "探", fill: "/" },
        { label: "Clipboard history", sub: ">text you copied", glyph: "写", fill: ">" },
        { label: "Screenshot", sub: "shot · shot ask why is this red", glyph: "影", fill: "shot" },
        { label: "Lock, sleep, restart", sub: "lock · sleep · reboot", glyph: "門", fill: "lock" }
    ]
    readonly property var rows: query ? results : hints
    signal ran(var cmd)
    signal done()
    signal filled()                      // a hint was typed for you: put the cursor back in the field

    function compute() {
        const i = intent, max = opts.maxResults || 8
        if (i.type === "agent") return [{ label: "Ask " + i.agent + ": " + i.prompt, sub: "New Orca agent in the active project", kind: "agent", agent: i.agent, prompt: i.prompt }]
        if (i.type === "power") return powerItems.filter(p => p.action === i.action).map(asked)
        if (i.type === "shot") return [{ label: { edit: "Screenshot a region", phone: "Screenshot to phone", ask: "Screenshot and ask " + (opts.agent || "claude") }[i.mode] || "Screenshot", sub: i.arg, kind: "shot", mode: i.mode, arg: i.arg }]
        if (i.type === "phone") return [{ label: { mirror: "Phone screen", ring: "Ring phone", send: "Send to phone" }[i.action], sub: i.arg || (Phone.device ? Phone.device.name : "no phone connected"), kind: "phone", action: i.action, arg: i.arg }]
        if (i.type === "url") return [{ label: "Open " + i.url, sub: "Browser", kind: "url", url: i.url }]
        if (i.type === "file") return C.rank(fileHits, "", max)
        if (i.type === "clip") return C.rank(clipItems, i.q, max)
        if (!i.q) return []
        return C.rank(apps.concat(C.CONTROLS, worlds, windows, C.settingsItems(Registry.manifests), powerItems.slice(2, 3)), i.q, max, habits.counts).map(asked)
    }

    // The pointer picks a row only when it moves: results appearing under a still mouse must not change what Enter runs.
    property string pointer: ""
    function point(x, y, i) { const at = x + "," + y; if (pointer !== "" && pointer !== at) selected = i; pointer = at }
    function asked(p) { return p.kind === "power" && confirm === p.action ? Object.assign({}, p, { label: p.label + " now?", sub: "Press again to do it" }) : p }

    function run(cmd) { ran(cmd); if (!dryRun) Quickshell.execDetached(cmd) }
    function expand(p) { return String(p).replace(/^~(?=\/|$)/, Paths.home) }

    function execute(item) {
        if (!item) return
        if (item.fill !== undefined) { query = item.fill; filled(); return }
        if (item.kind === "power" && P.ASK_FIRST.indexOf(item.action) >= 0 && confirm !== item.action) { confirm = item.action; return }
        const shot = Quickshell.env("XDG_RUNTIME_DIR") + "/os-rise-shot-" + Date.now() + ".png"
        switch (item.kind) {
        case "app":
            save(C.launched(habits, item.id))
            Bus.send("shape", "opening", item.label)
            const entry = entries.find(e => e.id === item.id)
            if (!dryRun && entry) {   // Quickshell runs the command but not its terminal
                if (entry.runInTerminal) Quickshell.execDetached({ command: ["kitty"].concat(entry.command), workingDirectory: entry.workingDirectory || Paths.home })
                else entry.execute()
            }
            ran(["app", item.label])
            break
        case "control": done(); Bus.send(item.bus[0], item.bus[1], item.bus[2]); query = ""; return   // closed first: the next panel takes the keyboard
        case "world": Bus.send("world", "set", item.id); break
        case "window": Hypr.dispatch("focuswindow address:0x" + String(item.address).replace(/^0x/, "")); ran(["window", item.label]); break
        case "setting": Bus.send("menu", "open", item.module); break
        case "power":   // our own lock screen needs no idle service in between
            if (item.action === "lock" && (Registry.status.gate || {}).state === "ready" && !dryRun) { Bus.send("gate", "lock"); break }
            run(P.COMMANDS[item.action]); break
        case "agent": if (!dryRun) Orca.newAgent(item.agent, item.prompt, ""); ran(["orca", "new", item.agent, item.prompt]); break
        case "url": run(["xdg-open", item.url]); break
        case "file": run(["xdg-open", item.path]); break
        case "clip": run(["sh", "-c", '"$1" decode "$2" | wl-copy', "sh", Paths.cliphist, item.id]); break
        case "shot":
            if (item.mode === "edit") run(["sh", "-c", 'grim -g "$(slurp)" - | swappy -f -'])
            else if (item.mode === "phone") run(["sh", "-c", 'grim -g "$(slurp)" "$1" && "$2" -d "$3" --share "$1"', "sh", shot, Paths.kdeconnect, Phone.device ? Phone.device.id : ""])
            else run(["sh", "-c", 'grim -g "$(slurp)" "$1" && "$2" terminal create --worktree active --focus --command "$3 $(printf %q "Look at the screenshot $1. $4")"',
                      "sh", shot, Paths.orca, opts.agent || "claude", item.arg || "What is on this screen?"])
            break
        case "phone":
            if (item.action === "mirror") { if (!dryRun) Phone.mirror(); ran(["scrcpy"]) }
            else if (item.action === "ring") { if (!dryRun) Phone.ring(); ran(["phone", "ring"]) }
            else { if (!dryRun) Phone.share(expand(item.arg)); ran(["phone", "send", expand(item.arg)]) }
            break
        }
        query = ""
        confirm = ""
        done()
    }

    onQueryChanged: {
        selected = 0
        confirm = ""
        const i = C.parse(query)   // not `intent`: that binding can still hold the previous query here
        if (i.type === "file") fileTimer.restart()
        if (i.type === "clip" && !clips.running && !clipItems.length) clips.running = true
    }
    function reset() { query = ""; clipItems = []; fileHits = []; confirm = ""; pointer = "" }
    function save(next) { habits = next; store.setText(JSON.stringify(next)) }

    Timer { id: fileTimer; interval: 150; onTriggered: { files.command = [Paths.fd, "--type", "f", "--max-results", "30", "-i", "--", C.parse(root.query).q || ".", root.expand(root.opts.fileRoot || Paths.home)]; files.running = true } }
    Process { id: files; stdout: StdioCollector { onStreamFinished: root.fileHits = C.files(text, Paths.home) } }
    Process { id: clips; command: [Paths.cliphist, "list"]; stdout: StdioCollector { onStreamFinished: root.clipItems = C.clips(text) } }
    FileView {
        id: store
        path: Paths.state + "/apps.json"
        atomicWrites: true
        printErrors: false
        onLoaded: root.habits = C.readState(text())
    }
    Component.onCompleted: {
        try { icons = JSON.parse(iconFile.text()) } catch (e) { /* first start: the finder makes it */ }
        Quickshell.execDetached(["mkdir", "-p", Paths.state, Paths.cache])
    }
}
