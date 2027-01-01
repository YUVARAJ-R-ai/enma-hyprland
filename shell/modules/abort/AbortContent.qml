import QtQuick
import Quickshell
import qs.core
import qs.services.orca
import qs.services.flightlog
import "../../services/voice/voice.js" as V
import "abort.js" as A

// Abort key (spec 6.1): first press interrupts every running agent (Ctrl-C: work and sessions
// are kept); a second press within 2 s kills them. It covers Orca panes and anything started
// through the cockpit tools (the agent screen, agent-driven browsers), which register their PIDs
// in $XDG_RUNTIME_DIR/os-rise/agent-pids. A flash, no dialog.
Item {
    id: root

    readonly property string moduleId: "abort"
    readonly property string tone: ((Settings.module("personality") || { options: {} }).options.voice) || "sarcastic"
    readonly property string pidDir: Paths.runtime + "/agent-pids"
    readonly property var crew: Orca.crew   // keeps the crew live from load, so the first press has targets
    property var state: null
    property string message: ""
    property bool dryRun: false
    readonly property bool flashing: flash.running
    signal ran(var cmd)

    function run(cmd) { ran(cmd); if (!dryRun) Quickshell.execDetached(cmd) }

    function press() {
        const r = A.press(state, Date.now())
        state = r.state
        const handles = A.targets(crew)
        const kill = r.action === "kill"
        handles.forEach(h => run(kill ? [Paths.orca, "terminal", "close", "--terminal", h]
                                      : [Paths.orca, "terminal", "send", "--terminal", h, "--interrupt", "--text", "\u0003"]))
        run(["sh", Paths.services + "/agents/kill-registered.sh", pidDir, kill ? "KILL" : "INT"])   // PID + start time must match
        message = V.line(kill ? "abortKill" : "abortInterrupt", tone, {}) || (kill ? "Agents stopped." : "Agents interrupted. Press again to stop them.")
        FlightLog.log("agent", kill ? "Abort: agents killed" : "Abort: agents interrupted", { targets: handles.length })
        flash.restart()
        return r.action
    }

    Connections { target: Bus; function onRequest(target, action, arg) { if (target === "abort") root.press() } }

    Rectangle { id: wash; anchors.fill: parent; color: Theme.hot; opacity: 0 }
    Column {
        id: label
        anchors.centerIn: parent
        opacity: 0
        spacing: 8
        Text { anchors.horizontalCenter: parent.horizontalCenter; text: "止"; font.family: Theme.fontKanji; font.weight: Font.Bold; font.pixelSize: 120; color: Theme.hotFg }
        Label { anchors.horizontalCenter: parent.horizontalCenter; text: root.message; font.pixelSize: 24; color: Theme.hotFg }
    }

    SequentialAnimation {
        id: flash
        ParallelAnimation {
            NumberAnimation { target: wash; property: "opacity"; from: 0; to: 0.72; duration: Theme.motion.fade }
            NumberAnimation { target: label; property: "opacity"; from: 0; to: 1; duration: Theme.motion.fade }
        }
        PauseAnimation { duration: Theme.motion.stamp }
        ParallelAnimation {
            NumberAnimation { target: wash; property: "opacity"; to: 0; duration: Theme.motion.unfurl }
            NumberAnimation { target: label; property: "opacity"; to: 0; duration: Theme.motion.unfurl }
        }
    }
}
