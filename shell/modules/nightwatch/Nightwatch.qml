import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.services.night

// Click-through overlay, mapped only after bedtime. `qs ipc call nightwatch preview true` to try it.
PanelWindow {
    readonly property string moduleId: "nightwatch"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: content.on
    mask: Region {}
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "os-rise-nightwatch"

    NightContent { id: content; anchors.fill: parent }

    IpcHandler { target: "nightwatch"; function preview(on: bool): string { Night.forced = on; return on ? "on" : "off" } }
}
