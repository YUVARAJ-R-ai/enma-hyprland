pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../../core"
import "hunter.js" as H

// Hunter System (spec 5.9, 11). hunter.py does everything outside the drawing: keys, network, the saved copy, unsent work.
// It reads when the panel opens and every 10 minutes, never behind a locked screen; no open connection.
Singleton {
    id: root

    property var answer: null            // hunter.py's last answer
    property string note: ""             // a line for the panel
    property double now: Date.now()
    property double lastTry: 0
    property int tries: 0                // without an answer, in a row
    readonly property var opts: (Settings.module("hunter") || { options: {} }).options
    readonly property var flags: (opts.money === true ? ["--money", "--month-start=" + Math.min(28, Math.max(1, opts.monthStart || 1))] : []).concat(opts.workouts !== false ? ["--workouts"] : [])
    readonly property var view: H.view(answer, now, ((Settings.module("bar") || {}).options || {}).clock24h === true)
    readonly property bool connected: view.connected
    readonly property bool busy: net.running
    signal questCompleted(string id, string title)
    signal news(var e)
    signal refused(var args)             // what was typed was not accepted, note says why

    // The panel opened, or a new day: not more often than once a minute.
    function refresh() {
        now = Date.now()
        if (now - lastTry > 60000 || !connected || (view.stale && H.dayKey(lastTry) !== H.dayKey(now))) sync()
    }
    function sync() {
        if (Bus.locked) return
        if (net.running) { net.more = true; return }
        retry.stop()
        lastTry = Date.now()
        net.command = helper(["sync"])
        net.running = true
    }
    function helper(args) { return [Paths.python, Paths.services + "/hunter/hunter.py"].concat(flags, args) }

    // Work is saved in a file first, one after the other, and only then sent.
    property var _todo: []
    property var _now: []
    function change(args) { _todo = _todo.concat([args]); next() }
    function next() {
        if (local.running || !_todo.length) return
        _now = _todo[0]
        local.command = helper(_now)
        _todo = _todo.slice(1)
        local.running = true
    }
    function reportDone(id) { change(["done", id]) }
    function addQuest(title) { change(["add", title]) }
    function addExpense(text) { change(["spend", text]) }
    function sendAgain(n) { change(["again", n]) }
    function drop(n) { change(["drop", n]) }
    function disconnect(sure) { change(sure ? ["disconnect", "--yes"] : ["disconnect"]) }
    function connectInTerminal() {
        return ["kitty", "--title", "Connect Hunter", "sh", "-c", '"$@"; echo; read -r -p "Enter to close. " _', "sh", Paths.python, Paths.services + "/hunter/hunter.py", "connect"]
    }

    function accept(a) {
        now = Date.now()
        answer = a
        note = a.note
        a.events.forEach(e => {
            if (e.kind === "finished") e.titles.forEach((t, i) => root.questCompleted(e.quests[i] || "", t))
            root.news(e)
        })
    }
    function parse(text) { try { return JSON.parse(text) } catch (e) { return null } }

    Process {
        id: local
        stdout: StdioCollector { id: localOut }
        onExited: {
            const a = root.parse(localOut.text)
            if (a) root.accept(a); else root.note = "The Hunter helper did not answer."
            if (!a || !a.ok) root.refused(root._now)
            if (root._todo.length) root.next()
            else if (a && a.ok && root._now[0] !== "show" && root.connected) root.sync()   // a refusal stays readable
        }
    }
    Process {
        id: net
        property bool more: false        // something was saved while this ran
        stdout: StdioCollector { id: netOut }
        onExited: {
            const a = root.parse(netOut.text)
            if (!a) { root.note = "The Hunter helper did not answer."; more = false; return }
            if (local.running || root._todo.length) more = true
            const tries = root.tries
            root.accept(a)
            const s = a.busy ? 5 : H.wait(a.again, tries)
            root.tries = a.again < 0 ? tries + 1 : 0
            if (a.again < 0 && !s) root.note = "Hunter does not answer. It will be tried again later."
            if (more && a.again === 0) { more = false; root.sync(); return }
            more = false
            if (s && root.connected) { retry.interval = s * 1000; retry.start() }
        }
    }
    Timer { id: retry; onTriggered: root.sync() }
    // rule-exception: R4 spec 11 asks for a read every 10 minutes; not while locked or not connected
    Timer { interval: 600000; repeat: true; running: root.connected && !Bus.locked; onTriggered: { root.tries = 0; root.sync() } }
    SystemClock { precision: SystemClock.Minutes; onHoursChanged: { const was = H.dayKey(root.now); root.now = Date.now(); if (was !== H.dayKey(root.now) && root.connected) root.sync() } }
    Connections { target: Bus; function onLockedChanged() { if (!Bus.locked && root.connected && Date.now() - root.lastTry > 600000) { root.tries = 0; root.sync() } } }
    readonly property string flagKey: flags.join(" ")
    onFlagKeyChanged: if (answer) sync()
    Component.onCompleted: { change(["show"]); start.start() }
    Timer { id: start; interval: 1500; onTriggered: if (root.connected) root.sync() }
}
