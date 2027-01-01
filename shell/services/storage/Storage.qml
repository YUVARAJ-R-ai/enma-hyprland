pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../../core"
import "storage.js" as S

// Storehouse data (spec 5.10): disk use per mount, the breakdown, cleanups, grouped processes.
Singleton {
    id: root

    readonly property var opts: (Settings.module("storehouse") || { options: {} }).options
    readonly property var mounts: Array.isArray(opts.mounts) ? opts.mounts : ["/home", "/mnt/drive1", "/mnt/drive2"]
    readonly property real warnAt: (opts.warnPct || 85) / 100
    readonly property real critAt: (opts.critPct || 95) / 100
    readonly property var roots: (Array.isArray(opts.projectRoots) ? opts.projectRoots : ["~/Drive1/projects", "/mnt/drive1/projects"]).map(r => String(r).replace(/^~(?=\/|$)/, Paths.home))
    property var disks: []
    readonly property var worst: disks.reduce((a, d) => (!a || d.pct > a.pct) ? d : a, null)
    readonly property string level: worst ? S.level(worst.pct, warnAt, critAt) : "ok"
    property var breakdown: null
    property bool scanning: false
    property var procs: []
    property var lastClean: null
    signal levelCrossed(string level, var disk)
    property string told: "ok"        // the level the owner already knows about
    readonly property bool cleaning: cleaner.running
    property var drives: []           // every partition, also those that aren't open
    property var trees: ({})          // folder -> what was measured there
    property string measuring: ""     // the folder being measured
    property var _queue: []

    function refresh() { if (!df.running) { df.command = ["df", "-B1", "--output=target,size,used,avail"].concat(mounts); df.running = true } }
    property bool _again: false       // something was cleared while looking: look once more
    function scan() { if (scanner.running) _again = true; else { scanning = true; scanner.running = true } }
    function clean(action, yes) {
        if (cleaner.running) return
        cleaner.what = action
        cleaner.command = tool(["clean", action].concat(yes ? ["--yes"] : []))
        cleaner.running = true
    }
    function loadProcs() { if (!ps.running) ps.running = true }

    onDisksChanged: judge()
    function judge() {
        if (!worst || !memory.ready) return
        const w = S.warning(told, worst.pct, warnAt, critAt)
        if (w.told !== told) { told = w.told; memory.setText(told) }
        if (w.tell) levelCrossed(told, worst)
    }
    FileView {
        id: memory
        property bool ready: false
        path: Paths.state + "/storage-told"
        printErrors: false
        onLoaded: { if (!ready) { root.told = text().trim() || "ok"; ready = true; root.judge() } }
        onLoadFailed: { ready = true; root.judge() }
    }

    function tool(args) { return ["env", "OS_RISE_PROJECT_ROOTS=" + roots.join(":"), Paths.python, Paths.services + "/storage/storehouse.py"].concat(args) }
    function loadDrives() { if (!lister.running) lister.running = true }
    // Shows what was measured last time at once, and measures again when that is a day old. `again`: now.
    function look(folder, again) {
        const t = trees[folder]
        if (again || (t && Date.now() - t.at > 86400000)) want("measure", folder)
        else if (!t && !S.look(trees, folder)) want("tree", folder)
    }
    function want(what, folder) {
        if (measuring === folder) return
        _queue = [[what, folder]].concat(_queue.filter(q => q[1] !== folder))
        if (measuring) looker.running = false   // what is on screen goes first; the other one starts over after it
        else nextLook()
    }
    function nextLook() {
        if (looker.running || !_queue.length) return
        const q = _queue[0]
        _queue = _queue.slice(1)
        looker.what = q[0]; looker.folder = q[1]
        measuring = q[0] === "measure" ? q[1] : ""
        looker.command = tool(q)
        looker.running = true
    }
    Process {
        id: lister
        command: root.tool(["drives"])
        stdout: StdioCollector { onStreamFinished: { try { root.drives = JSON.parse(text).drives } catch (e) { Log.warn("storage", "no list of drives") } } }
    }
    Process {
        id: looker
        property string what: ""
        property string folder: ""
        stdout: StdioCollector { id: found }
        onExited: {
            let r = null
            try { r = JSON.parse(found.text) } catch (e) { r = null }
            const got = !!r && !r.error
            const cut = what === "measure" && !r   // interrupted
            if (got) { const t = Object.assign({}, root.trees); t[folder] = r; root.trees = t }
            root.measuring = ""
            if (cut && root._queue.length) root._queue = root._queue.concat([["measure", folder]])
            else if (what === "tree" && (!got || Date.now() - r.at > 86400000)) root._queue = [["measure", folder]].concat(root._queue)
            root.nextLook()
        }
    }

    Process {
        id: df
        stdout: StdioCollector { onStreamFinished: root.disks = S.df(text) }
    }
    Process {
        id: scanner
        command: root.tool(["scan"])
        // A first look fills in as it goes; looking again keeps the old list until the new one is complete.
        stdout: SplitParser {
            onRead: line => { if (root._again) return; try { const b = JSON.parse(line); if (b.done || !root.breakdown || !root.breakdown.done) root.breakdown = b } catch (e) { Log.warn("storage", "scan: " + line) } }
        }
        onExited: { root.scanning = false; if (root._again) { root._again = false; root.scan() } root.breakdown = S.ended(root.breakdown) }
    }
    Process {
        id: cleaner
        property string what: ""
        stdout: StdioCollector {
            onStreamFinished: {
                let r = { error: "clean failed" }
                try { r = JSON.parse(text) } catch (e) { Log.warn("storage", "clean: " + text) }
                if (!r.dryRun && !r.error) root.breakdown = S.cleared(root.breakdown, cleaner.what)
                root.lastClean = r
                root.refresh(); root.loadDrives()
            }
        }
    }
    Process {
        id: ps
        command: ["ps", "-eo", "pid,ppid,rss,comm", "--no-headers"]
        stdout: StdioCollector { onStreamFinished: root.procs = S.procs(text) }
    }

    // rule-exception: R4 disk gauge refresh every 10 minutes (warnings at 85% / 95%)
    Timer { interval: 600000; repeat: true; running: true; onTriggered: root.refresh() }
    Component.onCompleted: refresh()
}
