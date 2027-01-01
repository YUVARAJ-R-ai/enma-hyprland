pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland

// Hyprland state for modules. Event-driven through Quickshell's IPC socket; no polling.
// With no Hyprland (tests), lists are empty and nothing is emitted.
Singleton {
    id: root

    readonly property var workspaces: Hyprland.workspaces.values
    readonly property int focusedWorkspaceId: Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : 0
    // The window in front (class + title), from Hyprland's activewindow event: drives focus tracking.
    property string activeClass: ""
    property string activeTitle: ""
    signal activeWindowChanged(string cls, string title)
    Connections {
        target: Hyprland
        function onRawEvent(ev) {
            if (ev.name !== "activewindow") return
            const i = ev.data.indexOf(",")
            root.activeClass = i < 0 ? ev.data : ev.data.substring(0, i)
            root.activeTitle = i < 0 ? "" : ev.data.substring(i + 1)
            root.activeWindowChanged(root.activeClass, root.activeTitle)
        }
    }
    property int lastId: 0

    // A real switch only: not the first value seen at startup.
    signal workspaceSwitched(int id)
    onFocusedWorkspaceIdChanged: {
        if (lastId !== 0 && focusedWorkspaceId !== 0 && focusedWorkspaceId !== lastId)
            workspaceSwitched(focusedWorkspaceId)
        if (focusedWorkspaceId !== 0) lastId = focusedWorkspaceId
    }

    function existingIds() { return workspaces.map(w => w.id) }
    function dispatch(cmd) { Hyprland.dispatch(cmd) }
}
