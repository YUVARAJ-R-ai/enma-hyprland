pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../../core"
import "flightlog.js" as F

// Flight Log (spec 5.3B): notifications, commits, agent actions, drift, quests and the owner's
// nightly line, appended as JSON lines to ~/.local/state/os-rise/flightlog-YYYY-MM.jsonl.
Singleton {
    id: root

    readonly property string dir: Paths.state + "/flightlog"
    function file(t) { return dir + "/" + F.monthFile(t) }
    property var today: []
    property var _pending: []

    function log(kind, text, extra) {
        const e = F.entry(kind, text, extra || {}, Date.now())
        _pending = _pending.concat([F.serialize(e)])
        today = F.add(today, e)
        if (!writer.running) flush()
        return e
    }
    function journal(text) { return log("journal", text, {}) }

    function flush() {
        if (!_pending.length) return
        const lines = _pending.join("\n") + "\n"
        _pending = []
        writer.command = ["sh", "-c", 'mkdir -p "$1" && printf "%s" "$2" >> "$3"', "sh", dir, lines, file(Date.now())]
        writer.running = true
    }

    SystemClock { precision: SystemClock.Minutes; onHoursChanged: root.today = F.day(root.today, Date.now()) }   // midnight: a new day, an empty list

    Process { id: writer; onRunningChanged: if (!running) root.flush() }

    FileView {
        id: reader
        path: root.file(Date.now())
        printErrors: false
        onLoaded: root.today = F.day(F.parse(text()), Date.now())
    }

    // Keep three months: delete older month files once at start.
    Process {
        id: prune
        command: ["sh", "-c", 'ls -1 "$1" 2>/dev/null', "sh", root.dir]
        stdout: StdioCollector {
            onStreamFinished: {
                const old = F.expired(text.split("\n"), Date.now(), 3)
                if (old.length) Quickshell.execDetached(["rm", "-f"].concat(old.map(f => root.dir + "/" + f)))
            }
        }
    }
    Component.onCompleted: prune.running = true
}
