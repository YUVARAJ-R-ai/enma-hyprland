import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// Variant "dock": the overview is the dock's Desktops page.
Scope {
    readonly property string moduleId: "wartable"
    function show() { Bus.send("shape", "page", "desktops") }
    Connections { target: Bus; function onRequest(target, action) { if (target === "wartable" && action !== "close") show() } }
    Shortcut { name: "overview"; description: "Desktops"; onPressed: show() }
    IpcHandler { target: "wartable"; function toggle(): string { show(); return "dock" } }
}
