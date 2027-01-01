import QtQuick
import Quickshell
import Quickshell.Wayland

// Full-screen, click-through overlay that is mapped only while the stamp plays.
PanelWindow {
    readonly property string moduleId: "stamp"

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: mark.active
    mask: Region {}
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "os-rise-stamp"

    SealMark { id: mark; anchors.fill: parent }
}
