import QtQuick
import qs.core

// Variant "drawer": the whole screen, preloaded with its icons. Super+D (os-rise:cmdline) or `qs ipc call cmdline toggle`.
PanelShell {
    id: win

    readonly property string moduleId: "cmdline"
    anchors { top: true; bottom: true; left: true; right: true }
    insetTop: 0; insetRight: 0; insetBottom: 0; insetLeft: 0
    entrance: "none"
    keep: true
    ns: "os-rise-cmdline"
    name: "cmdline"
    onOpenChanged: if (open) content.opened()

    DrawerContent { id: content; anchors.fill: parent; onDone: win.open = false }

    Shortcut { name: "cmdline"; description: "Apps and search"; onPressed: win.open = !win.open }
}
