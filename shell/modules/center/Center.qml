import QtQuick
import qs.core

// Right-edge panel, preloaded. Super+N (os-rise:center) or `qs ipc call center toggle`.
PanelShell {
    id: win

    readonly property string moduleId: "center"
    contentW: 500
    contentH: 800
    entrance: "unfurl"
    ns: "os-rise-center"
    name: "center"
    onOpenChanged: if (open) content.summarize()

    CenterContent { id: content; anchors.fill: parent; showing: win.up; onLeave: win.open = false }

    Shortcut { name: "center"; description: "Notification centre"; onPressed: win.open = !win.open }
}
