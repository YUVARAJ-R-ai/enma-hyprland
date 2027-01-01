import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.core

// Full-screen, click-through flash. Super+Escape (os-rise:abort) or `qs ipc call abort press`.
PanelWindow {
    id: win

    readonly property string moduleId: "abort"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: content.flashing
    mask: Region {}
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "os-rise-abort"

    AbortContent { id: content; anchors.fill: parent }

    Shortcut { name: "abort"; description: "Abort agents (press twice to kill)"; onPressed: content.press() }
    IpcHandler { target: "abort"; function press(): string { return content.press() } }
}
