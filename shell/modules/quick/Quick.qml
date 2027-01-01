import QtQuick
import Quickshell.Io
import qs.core

// Top-right panel, preloaded (opening is a visibility flip). Super+A or `qs ipc call quick toggle`.
PanelShell {
    id: win

    readonly property string moduleId: "quick"
    contentW: 500
    contentH: Math.min(980, content.implicitHeight)
    entrance: "slash"
    ns: "os-rise-quick"
    name: "quick"
    onOpenChanged: if (open) content.refresh()

    QuickContent { id: content; anchors.fill: parent }

    IpcHandler {
        target: "loadouts"
        function apply(name: string): string { content.apply(name); return name }
    }
    Shortcut { name: "quick"; description: "Quick settings"; onPressed: win.open = !win.open }
}
