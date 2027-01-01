pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.core

// The overview window. The table is created on open and destroyed after close (spec 5.8.10).
// Super+Tab (os-rise:overview) or `qs ipc call wartable toggle`.
PanelWindow {
    id: win

    readonly property string moduleId: "wartable"
    property real tilt: 38
    property bool open: false

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: open
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "os-rise-wartable"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    Loader {
        anchors.fill: parent
        active: win.open
        focus: true
        sourceComponent: WarContent {
            tilt: win.tilt
            onChosen: win.open = false
            onDismissed: win.open = false
            Component.onCompleted: play()
        }
        Keys.onEscapePressed: win.open = false
        Keys.onPressed: ev => {   // 1-9 march straight there
            const n = ev.key - Qt.Key_0
            if (n >= 1 && n <= 9 && item) { (item as WarContent).choose(n); ev.accepted = true }
        }
    }

    Connections { target: Bus; function onRequest(target, action) { if (target === "wartable") win.open = action === "toggle" ? !win.open : action !== "close" } }
    Shortcut { name: "overview"; description: "War Table"; onPressed: win.open = !win.open }
    IpcHandler { target: "wartable"; function toggle(): string { win.open = !win.open; return win.open ? "open" : "closed" } }
}
