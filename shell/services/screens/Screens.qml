pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "../../core"
import "screens.js" as S

// The screens and how they are used together. Hyprland says when one comes or goes; nothing polls.
Singleton {
    id: root

    property var list: []
    readonly property var laptop: S.own(list)
    readonly property var projector: S.other(list)
    readonly property string mode: S.mode(list)
    readonly property var opts: (Settings.module("display") || { options: {} }).options
    property var saved: ({})             // screen -> { mode, size, scale, side }
    property string known: ""            // the projector that was there at the last look
    property bool looked: false
    property var trial: null             // { undo: [lines], keep: {...} }: a change that may leave the owner without a picture
    property bool dryRun: false
    signal arrived()                     // a projector was plugged in and the owner should choose
    signal ran(var lines)

    function pref(m) { return saved[S.key(m)] || {} }
    function prefs() { return { own: pref(laptop), other: pref(projector) } }
    function remember(m, values) {
        const s = Object.assign({}, saved)
        s[S.key(m)] = Object.assign({}, s[S.key(m)], values)
        saved = s
        store.setText(JSON.stringify(s))
    }
    function run(lines) {
        if (!lines.length) return
        ran(lines)
        if (!dryRun && Paths.inHyprland) { setter.command = ["hyprctl", "--batch", S.batch(lines)]; setter.running = true }
    }
    // Risky changes come back by themselves unless the owner says "keep it".
    function risk(lines, done) {
        const undo = trial ? trial.undo : S.lines(list, mode, prefs())
        run(lines)
        trial = { undo: undo, done: done }
        back.restart()
    }
    function choose(want) {
        const p = projector
        if (!p) return
        const lines = S.lines(list, want, prefs())
        if (want === "projector") return risk(lines, () => remember(p, { mode: want }))
        trial = null; back.stop()
        run(lines)
        remember(p, { mode: want })
    }
    function set(m, values) {   // size, scale or side of one screen
        const p = prefs()
        const mine = !!laptop && m.name === laptop.name   // by name: a list row holds a copy
        p[mine ? "own" : "other"] = Object.assign({}, mine ? p.own : p.other, values)
        risk(S.lines(list, mode, p), () => remember(m, values))
    }
    function keep() { const t = trial; trial = null; back.stop(); if (t) t.done() }
    function undo() { const t = trial; trial = null; back.stop(); if (t) run(t.undo) }
    Timer { id: back; interval: 15000; onTriggered: root.undo() }

    function look() { if (!reader.running) reader.running = true; else again = true }
    property bool again: false
    function seen(text) {
        const l = S.read(text)
        if (!l) return Log.warn("screens", "could not read the list of screens")
        list = l
        const now = projector ? projector.name : "", before = known, first = !looked
        known = now; looked = true
        if (before && before !== now) { trial = null; back.stop(); run(S.unplugged(l, before)) }
        else if (!now && laptop && laptop.disabled) run(S.unplugged(l, ""))
        if (now && before !== now && (!first || mode === "extend")) {
            const last = pref(projector).mode
            if (opts.ask === false && last) choose(last)
            else if (opts.ask !== false) arrived()
        } else if (first && Object.keys(pref(laptop)).length) run(S.lines(l, mode, prefs()))
    }
    Process {
        id: reader
        command: ["hyprctl", "monitors", "all", "-j"]
        stdout: StdioCollector { onStreamFinished: root.seen(text) }
        onExited: if (root.again) { root.again = false; Qt.callLater(root.look) }
    }
    Process {
        id: setter
        stdout: StdioCollector { onStreamFinished: if (/err|invalid/i.test(text)) Log.warn("screens", text.trim()) }
        onExited: settle.restart()
    }
    Timer { id: settle; interval: 300; onTriggered: root.look() }    // one change sends several events
    Connections {
        target: Hyprland
        function onRawEvent(ev) {
            if (/^monitor(added|removed)$/.test(ev.name)) settle.restart()
            // A rebuild puts the login rules back.
            if (ev.name === "configreloaded" && root.looked) { root.run(S.lines(root.list, root.mode, root.prefs())) }
        }
    }
    // Switched off for "laptop only", a projector's cable no longer reaches Hyprland's events; the system's do.
    Process {
        running: root.mode === "laptop" && Paths.inHyprland && !root.dryRun
        command: ["udevadm", "monitor", "--udev", "--subsystem-match=drm"]
        stdout: SplitParser { onRead: line => { if (line.indexOf("change") >= 0) settle.restart() } }
    }
    FileView {
        id: store
        path: Paths.state + "/screens.json"; atomicWrites: true; printErrors: false
        onLoaded: { try { const v = JSON.parse(text()); if (v && typeof v === "object" && !Array.isArray(v)) root.saved = v } catch (e) { /* torn file: starts again */ } root.start() }
        onLoadFailed: root.start()
    }
    function start() { if (!looked && Paths.inHyprland && !dryRun) look() }
}
