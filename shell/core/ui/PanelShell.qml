import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import ".."

// A cockpit panel window: preloaded and hidden, so opening is a visibility flip (spec 5.8.11).
// Every panel stands on the dock and rises out of it, so they all share one place. Set contentW/contentH on the instance; put the content inside. Esc or a click
// anywhere else closes it.
PanelWindow {
    id: win

    property bool open: false
    // Bus target and IPC target: `qs ipc call <name> toggle`, Bus.send(<name>, "toggle").
    property string name: ""
    property string entrance: "slash"
    property string ns: "os-rise-panel"
    property bool grabKeys: true
    // Stay mapped while closed, under every window, fully transparent and click-through. Hiding a layer window throws its
    // textures and shaders away, so a big panel would need half a second to come back. Costs one screen of memory.
    property bool keep: false
    readonly property bool up: open || ent.animating
    // The panel's own size; the window adds room around it for the shadow and glow.
    property int contentW: 400
    property int contentH: 300
    readonly property bool dock: (Settings.module("shape") || { enabled: false }).enabled
    property int insetTop: 40
    property int insetRight: 36
    property int insetBottom: !dock ? 36 : Theme.shape === "suit" ? 82 : 62   // the panel's edge meets the dock's
    property int insetLeft: 36
    implicitWidth: contentW + insetLeft + insetRight
    implicitHeight: contentH + insetTop + insetBottom
    anchors.bottom: true
    mask: Region { item: !win.keep || win.up ? ent : null }
    default property alias content: ent.content

    visible: keep || up
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: keep && !up ? WlrLayer.Background : WlrLayer.Overlay
    WlrLayershell.namespace: ns
    // A panel is given the keyboard when it appears; a kept one is already there and has to take it.
    WlrLayershell.keyboardFocus: !open || !grabKeys ? WlrKeyboardFocus.None : keep ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand

    Entrance {
        id: ent
        anchors { fill: parent; topMargin: win.insetTop; rightMargin: win.insetRight; bottomMargin: win.insetBottom; leftMargin: win.insetLeft }
        style: win.entrance
        rise: win.entrance === "none" ? 0 : 44
        shown: win.open
        rest: win.keep ? 0.0015 : 0
        focus: true
        Keys.onEscapePressed: win.open = false
    }

    onOpenChanged: if (grabKeys) { if (open) PanelFocus.opened(win); else PanelFocus.closed(win) }
    Component.onDestruction: PanelFocus.closed(win)

    Connections {
        target: Bus
        function onRequest(target, action, arg) {
            if (target !== win.name) return
            win.open = action === "toggle" ? !win.open : action !== "close"
        }
    }
    IpcHandler {
        target: win.name
        enabled: win.name !== ""
        function toggle(): string { win.open = !win.open; return win.open ? "open" : "closed" }
        function show(): string { win.open = true; return "open" }
        function hide(): string { win.open = false; return "closed" }
    }
}
