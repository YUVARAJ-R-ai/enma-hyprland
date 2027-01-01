import QtQuick
import qs.core

// Crew panel, preloaded. Super+C (os-rise:crew).
PanelShell {
    id: win

    readonly property string moduleId: "crew"
    contentW: 520
    contentH: Math.min(900, content.implicitHeight)
    entrance: "materialize"
    ns: "os-rise-crew"
    name: "crew"

    CrewContent { id: content; anchors.fill: parent }

    Shortcut { name: "crew"; description: "Crew"; onPressed: win.open = !win.open }
}
