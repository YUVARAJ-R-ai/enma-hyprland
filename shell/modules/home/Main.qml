import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.core

// A window that an agent opened belongs beside Orca, not on the desktop the owner is using. bring.py decides and moves it.
Scope {
    id: root
    readonly property string moduleId: "home"
    readonly property bool on: !Settings.safeMode && ((Settings.module(moduleId) || { options: {} }).options.bring !== false)
    property var waiting: []

    function next() {
        if (mover.running || !waiting.length) return
        mover.command = [Paths.python, Registry.root + "/modules/home/bring.py"].concat(waiting)
        waiting = []
        mover.running = true
    }
    Connections {
        target: Hyprland
        function onRawEvent(ev) {
            if (ev.name !== "openwindow" || !root.on) return
            root.waiting = root.waiting.concat("0x" + ev.data.split(",")[0])
            root.next()
        }
    }
    Process {
        id: mover
        stderr: StdioCollector { id: complaints }
        onExited: code => { if (code !== 0) Log.warn(root.moduleId, complaints.text.trim().split("\n").pop()); root.next() }
    }
}
