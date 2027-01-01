pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../../core"
import "crew.js" as C

// Orca crew (spec 6.1). Event-driven: Orca's hook writes last-status.json on every agent event;
// a change re-reads `orca terminal list --json` once. Orca stays the agent manager.
Singleton {
    id: root

    property var terminals: []
    property var status: ({})
    property bool available: false
    readonly property var crew: C.crew(terminals, status)
    readonly property var groups: C.groups(crew)
    readonly property var counts: C.counts(crew)
    property var _prev: ({})
    property bool _loaded: false
    signal agentEvent(var member, string state)

    function refresh() { if (!list.running) list.running = true }

    function run(args) { Quickshell.execDetached([Paths.orca].concat(args)) }
    function focus(handle) {
        run(["terminal", "switch", "--terminal", handle])
        if (Paths.inHyprland) Quickshell.execDetached(["hyprctl", "dispatch", "focuswindow", "class:^([Oo]rca)$"])
    }
    function interrupt(handle) { run(["terminal", "send", "--terminal", handle, "--interrupt", "--text", "\u0003"]) }
    function close(handle) { run(["terminal", "close", "--terminal", handle]) }
    function newAgent(agent, prompt, path) {
        const quoted = "'" + String(prompt).replace(/'/g, "'\\''") + "'"
        run(["terminal", "create", "--worktree", path ? "path:" + path : "active", "--command", agent + " " + quoted, "--focus"])
    }

    onCrewChanged: {
        const now = {}
        crew.forEach(m => {
            now[m.handle] = m.state
            const was = _prev[m.handle]
            if (_loaded && was && was !== m.state && (m.state === "finished" || m.state === "needs")) agentEvent(m, m.state)
        })
        _prev = now
        if (terminals.length || status.entries) _loaded = true
    }

    FileView {
        path: Paths.orcaStatus
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            // Orca may still be writing: keep the last good one, or every finished agent would be announced again.
            try { root.status = JSON.parse(text()) || {} } catch (e) { return }
            debounce.restart()
        }
    }
    Timer { id: debounce; interval: 300; onTriggered: root.refresh() }

    Process {
        id: list
        command: [Paths.orca, "terminal", "list", "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const r = JSON.parse(text)
                    root.terminals = (r.result && r.result.terminals) || []
                    root.available = true
                } catch (e) { root.available = false }
            }
        }
    }
    Component.onCompleted: refresh()
}
