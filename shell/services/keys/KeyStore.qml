pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../../core"
import "keys.js" as K

// The key manager (Zepher; not called Keys, which is Qt's own), only through its command line and only while the panel is open. No key value ever comes back
// from it; a new one goes in on stdin and is kept nowhere. Whatever Zepher does, this only ever changes `failed`.
Singleton {
    id: root

    property bool open: false            // the panel is
    property var keys: null              // the last good answers
    property var status: null
    property var failed: null            // why the last look failed: { code, text, retry }
    property string note: ""             // why the last change failed
    property string noteCode: ""
    readonly property bool busy: change.running
    readonly property bool looking: look.running || look2.running
    readonly property var state: K.state(status)
    signal changed(string verb, string name)   // saved
    property int readLimit: 2000

    // The desktop's search path may not have npm's folder in it. A missing program ends with 127, like in a terminal.
    function command(args) {
        const p = String(((Settings.module("keys") || {}).options || {}).program || "zepher").replace(/^~(?=\/)/, Paths.home)
        return ["sh", "-c", 'PATH="$PATH:$HOME/.npm-global/bin:/run/current-system/sw/bin"; exec "$@"', "sh", p, "key"].concat(args)
    }

    function refresh() {
        if (!open) return
        if (looking) { again = true; return }
        again = false
        look.start(["status", "--json"])
        look2.start(["list", "--json"])
    }
    property bool again: false           // something changed while looking
    function looked() {
        if (look.running || look2.running) return   // not `looking`: that is still the old value here
        const s = look.answer, l = look2.answer
        if (s.ok) status = s.data
        if (l.ok) keys = l.data
        failed = s.ok ? l.ok ? null : l : s
        if (again) refresh()
        else if (open && !failed && !state.setup && !watch.tried) { watch.tried = true; watch.running = true }
    }

    // verb: add, replace, remove, allow or setup. `value` only for add and replace.
    function run(verb, name, scope, projectId, value, agents) {
        if (change.running) return
        note = ""; noteCode = ""
        change.verb = verb; change.name = name
        change.limit = verb === "setup" ? 60000 : 15000   // setup may wait for the keyring's password window
        change.start(verb === "setup" ? ["setup", "--json"]
            : [verb, name].concat(verb === "remove" ? ["--yes"] : verb === "allow" ? ["--agents", agents] : [], K.where(scope, projectId), ["--json"]), value)
    }

    onOpenChanged: {
        watch.tried = false
        if (open) { note = ""; noteCode = ""; refresh() } else watch.running = false
    }

    // One command, its time limit and its answer.
    component Call: Process {
        id: call
        property int limit: root.readLimit
        property bool late: false
        property bool crashed: false
        property int exit: -1
        property string value: ""
        property var answer: null
        signal ended()
        function start(args, secret) {
            late = false; crashed = false; exit = -1; answer = null
            value = secret || ""
            stdinEnabled = value !== ""
            command = root.command(args)
            running = true
            clock.restart()
        }
        stdout: StdioCollector { id: out }
        stderr: StdioCollector { }      // never shown and never logged
        onStarted: { if (value) { write(value + "\n"); value = ""; stdinEnabled = false } }
        onExited: (code, how) => { exit = code; crashed = how !== 0 }
        onRunningChanged: {
            if (running) return
            clock.stop()
            value = ""
            answer = K.read({ late: late, crashed: crashed, exit: exit, out: out.text })
            ended()
        }
        readonly property Timer clock: Timer { interval: call.limit; onTriggered: { call.late = true; call.signal(9) } }
    }
    Call { id: look; onEnded: root.looked() }
    Call { id: look2; onEnded: root.looked() }
    Call {
        id: change
        property string verb: ""
        property string name: ""
        onEnded: {
            if (answer.ok) root.changed(verb, name)
            else { root.note = answer.text; root.noteCode = answer.code }
            root.refresh()
        }
    }
    // Optional: tells when keys were saved elsewhere. One try each time the panel opens.
    Process {
        id: watch
        property bool tried: false
        command: root.command(["watch"])
        stdout: SplitParser { onRead: line => { try { if (JSON.parse(line).event === "changed") soon.restart() } catch (e) { } } }
    }
    Timer { id: soon; interval: 150; onTriggered: root.refresh() }
}
