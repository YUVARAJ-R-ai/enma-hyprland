import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.core
import qs.services.hypr
import "cockpit.js" as C

// Hold Super to see the cockpit, let go to put it away; a tap opens the living shape (the dock). Opened over Bus or IPC it stays until Esc or a click on empty space.
PanelWindow {
    id: win

    readonly property string moduleId: "cockpit"
    readonly property bool bySuper: (Settings.module(moduleId) || { options: {} }).options.holdSuper !== false
    property bool stay: false
    property bool compositorWaits: false   // Hyprland's long-press bind already waited, and any other key cancelled it

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: content.active
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "os-rise-cockpit"
    WlrLayershell.keyboardFocus: content.shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    function show(pinned) { hold.stop(); stay = pinned; content.shown = true; content.forceActiveFocus() }
    function hide() { hold.stop(); stay = false; content.shown = false }
    property double lastBusy: 0            // a Super+mouse drag began: Hyprland's long press doesn't notice those
    function superDown() { if (!bySuper || content.shown || Date.now() - lastBusy < 600) return; if (compositorWaits) show(false); else hold.start() }
    // A tap opens the dock. Not after a hold, and not after Super was used with the mouse (Hyprland only rules out other keys).
    property double lastHold: 0
    property bool mouse: false
    function tapped() {
        if (mouse || content.shown || Date.now() - lastHold < 400 || (Settings.module(moduleId) || { options: {} }).options.tapSuper === false) return
        Bus.send("shape", "toggle")
    }
    Connections { target: Hyprland; function onRawEvent(ev) { if (ev.name === "custom" && ev.data === "os-rise-tap") Qt.callLater(win.tapped) } }
    Timer { id: forget; interval: 200; onTriggered: win.mouse = false }
    function superUp() { hold.stop(); if (content.shown && !stay) { lastHold = Date.now(); hide() } }

    CockpitContent {
        id: content
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: win.hide()
        // The release bind is skipped when another modifier is down; the key itself still arrives here.
        Keys.onReleased: ev => { if (ev.key === Qt.Key_Super_L || ev.key === Qt.Key_Super_R || ev.key === Qt.Key_Meta) win.superUp() }
        onDone: win.hide()
    }

    // One panel at a time: opening another closes this one, and the other way round.
    QtObject {
        id: turn
        property bool open: false
        readonly property bool keep: true
        onOpenChanged: if (open) PanelFocus.opened(turn); else { PanelFocus.closed(turn); if (content.shown) win.hide() }
    }
    Connections { target: content; function onShownChanged() { turn.open = content.shown } }

    // Super was held for a shortcut after all: something else happened, so stay out of the way.
    // (Not the window title: terminals with agents change it all the time.)
    function busy() { hold.stop(); if (content.shown && !stay) hide() }
    Connections { target: Hypr; function onWorkspaceSwitched() { win.busy() } function onActiveClassChanged() { win.busy() } }

    Timer { id: hold; interval: 220; onTriggered: win.show(false) }
    Process {
        running: Paths.inHyprland
        command: ["hyprctl", "binds", "-j"]
        stdout: StdioCollector { onStreamFinished: win.compositorWaits = C.longPress(text) }
    }

    Shortcut { name: "summon"; description: "Cockpit (hold Super)"; onPressed: win.superDown(); onReleased: win.superUp() }
    Shortcut { name: "summon-hide"; description: "Super let go"; onPressed: { forget.stop(); win.mouse = false } onReleased: { win.superUp(); forget.restart() } }
    Shortcut { name: "super-mouse"; description: "Super with a mouse button: not a hold and not a tap"; onPressed: { win.mouse = true; win.lastBusy = Date.now(); win.busy() } }
    Connections {
        target: Bus
        function onRequest(target, action, arg) {
            if (target !== "cockpit") return
            if (action === "hide" || (action === "toggle" && content.shown)) win.hide()
            else win.show(true)
        }
    }
    IpcHandler {
        target: "cockpit"
        function toggle(): string { if (content.shown) win.hide(); else win.show(true); return content.shown ? "shown" : "hidden" }
        // not show/hide: `qs ipc call cockpit show` reads "show" as its own command
        function open(): string { win.show(true); return "shown" }
        function close(): string { win.hide(); return "hidden" }
    }
}
