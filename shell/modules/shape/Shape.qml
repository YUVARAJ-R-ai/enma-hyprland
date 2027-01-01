import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.core
import qs.services.hypr
import qs.services.copilot
import "shape.js" as S

// The living shape's window: clear, over the whole screen. Only the shape itself takes clicks, until it is open: then a click
// anywhere else closes it. (Hyprland gives every click to the window that has the keyboard, so no other window could catch it.)
// It sinks to a thin line when a window is in its place (option "hide"), reserves no space (option "reserve") and goes away while a fullscreen window is in front, except to ask or show a level.
// shortcut: one shape on the main screen, give each screen its own if a second monitor becomes normal.
PanelWindow {
    id: win

    readonly property string moduleId: "shape"
    readonly property var monitor: Hyprland.monitorFor(screen)
    readonly property bool full: !!monitor && !!monitor.activeWorkspace && monitor.activeWorkspace.hasFullscreen

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: !(full && content.still)
    mask: Region { item: content.open ? content : content.hit; Region { item: content.sunk ? content.line : null } }
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "os-rise-shape"
    WlrLayershell.keyboardFocus: content.wantsKeys ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    MouseArea { anchors.fill: parent; enabled: content.open; acceptedButtons: Qt.AllButtons; onPressed: content.dismiss() }
    ShapeContent { id: content; anchors.fill: parent; focus: true; blocked: win.full }
    PanelWindow {   // keeps the strip free (option "reserve")
        visible: content.opts.reserve === true
        screen: win.screen
        anchors { left: true; right: true; bottom: true }
        implicitHeight: 1
        exclusiveZone: 62
        color: "transparent"
        mask: Region {}
        WlrLayershell.namespace: "os-rise-shape-strip"
    }

    // One panel at a time: opening another closes this one, and the other way round.
    QtObject {
        id: turn
        property bool open: false
        readonly property bool keep: true
        onOpenChanged: if (open) PanelFocus.opened(turn); else { PanelFocus.closed(turn); if (content.open) content.dismiss() }
    }
    // One that opened by itself closes on a click elsewhere too, but it never takes the place of a panel in use.
    readonly property bool wanted: content.open && (content.wantsKeys || PanelFocus.panel === null || PanelFocus.panel === turn)
    function take() { turn.open = wanted }
    onWantedChanged: Qt.callLater(take)   // not at once: it changes what `wanted` looks at

    // Is a window in the shape's place? Hyprland's events say when to look again; nothing polls.
    // shortcut: dragging or resizing with the mouse sends no event, so the shape follows at the next focus change or touch.
    property string special: ""   // the special workspace on show
    readonly property var events: ["openwindow", "closewindow", "movewindow", "changefloatingmode", "fullscreen", "workspace", "focusedmon", "activewindow", "activespecial", "togglegroup", "moveintogroup", "moveoutofgroup", "pin", "minimized", "configreloaded"]
    Connections {
        target: Hyprland
        function onRawEvent(ev) {
            if (ev.name === "openwindow") content.windowOpened()
            if (ev.name === "activespecial") win.special = ev.data.split(",")[0]
            if (win.events.indexOf(ev.name) >= 0) look.restart()
        }
    }
    Connections { target: content; function onNearChanged() { look.restart() } }
    Timer { id: look; interval: 60; running: true; onTriggered: Hyprland.refreshToplevels() }   // several events, one question
    Binding {
        content.covered: !!win.monitor && !!win.monitor.activeWorkspace && S.covered(Hyprland.toplevels.values.map(t => t.lastIpcObject), win.monitor.activeWorkspace.id, win.special, {
            x: win.monitor.x + (win.screen ? win.screen.width : 0) / 2 - content.half, y: win.monitor.y + (win.screen ? win.screen.height : 0) - 57, width: 2 * content.half, height: 57 })
    }
    Connections { target: Hypr; function onWorkspaceSwitched(id) { content.arrived(id) } }
    Shortcut { name: "lens"; description: "Google Lens: choose a part of the screen"; onPressed: content.act({ kind: "web", id: "lens", label: "Lens" }) }
    Shortcut { name: "helper"; description: "Ask the helper on this computer"; onPressed: content.turnTo("helper") }
    Shortcut { name: "shape"; description: "Open the living shape"; onPressed: content.toggle() }
    IpcHandler {   // tools/ask: the same helper in the terminal
        target: "helper"
        function wake(): string { Copilot.wake(); return state() }
        function state(): string { return JSON.stringify({ sock: Copilot.sock, trouble: Copilot.trouble }) }
    }
    IpcHandler {
        target: "shape"
        function toggle(): string { content.toggle(); return content.kind }
        function open(): string { content.show("menu"); return content.kind }
        function close(): string { content.dismiss(); return content.kind }
        function opening(name: string): string { content.openingApp(name); return "ok" }
        function state(): string { return JSON.stringify({ kind: content.kind, text: content.rightText, shape: content.shape, sunk: content.sunk }) }
    }
}
