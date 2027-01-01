import QtQuick
import Quickshell
import Quickshell.Wayland

// Full-screen overlay; only the visible cards take input (mask), the rest clicks through.
PanelWindow {
    id: win

    readonly property string moduleId: "notify"

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: content.hasRavens || content.system !== null || content.whisper !== null || content.spark.active
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "os-rise-notify"
    mask: Region {
        Region { item: content.hasRavens ? content.roostArea : null }
        Region { item: content.system !== null ? content.systemArea : null }
    }
    // The keyboard only while you type a reply.
    WlrLayershell.keyboardFocus: content.replying ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    NotifyContent { id: content; anchors.fill: parent }
}
