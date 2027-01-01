pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.core

// The music session's window. Everything in it is created on open and destroyed after close: no textures, no cava, no clock.
// Shortcut os-rise:music, Bus "music", or `qs ipc call music toggle`.
PanelWindow {
    id: win

    readonly property string moduleId: "music"
    property bool open: false
    readonly property bool keep: true     // fills the screen: no sheet needed to catch clicks beside it
    onOpenChanged: if (open) PanelFocus.opened(win); else PanelFocus.closed(win)

    function request(action) { open = action === "toggle" ? !open : action !== "close" }

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: open || shown.opacity > 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "os-rise-music"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    Loader {
        id: shown
        anchors.fill: parent
        active: win.visible
        focus: true
        // The wallpaper fades in over the windows, and its background turns into the drawing.
        readonly property bool on: win.open && status === Loader.Ready && (item as MusicContent).ready
        property real scene: on ? 1 : 0
        opacity: on ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.motion.snap } }
        Behavior on scene { NumberAnimation { duration: Theme.motion.pulse; easing.type: Easing.InOutSine } }
        sourceComponent: MusicContent { reveal: shown.scene; onClosed: win.open = false }
    }

    Shortcut { name: "music"; description: "Music session"; onPressed: win.request("toggle") }
    Connections {
        target: Bus
        function onRequest(target, action, arg) {
            if (target === "music") win.request(action)
            else if (target === "gate" && action === "lock") win.open = false
        }
    }
    IpcHandler {
        target: "music"
        function toggle(): string { win.request("toggle"); return win.open ? "open" : "closed" }
        function open(): string { win.request("open"); return "open" }
        function close(): string { win.request("close"); return "closed" }
    }
}
