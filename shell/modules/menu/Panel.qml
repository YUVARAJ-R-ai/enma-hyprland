import QtQuick
import qs.core

// Settings window, centred and preloaded. Super+Shift+M, the command line, or
// `qs ipc call menu toggle`. A Bus "open" may name the page or module to show.
PanelShell {
    id: win

    readonly property string moduleId: "menu"
    contentW: 1180
    contentH: 820
    entrance: "slash"
    ns: "os-rise-menu"
    name: "menu"

    MenuContent { id: content; anchors.fill: parent; showing: win.open }

    Connections {
        target: Bus
        function onRequest(target, action, arg) { if (target === "menu" && arg) content.picked = arg }
    }
    Shortcut { name: "menu"; description: "Settings"; onPressed: win.open = !win.open }
    onOpenChanged: if (open) content.focusSearch()
}
