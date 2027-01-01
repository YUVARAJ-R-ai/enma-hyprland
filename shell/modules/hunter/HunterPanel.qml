import QtQuick
import qs.core
import qs.services.hunter

// Hunter panel; opening it refreshes the read (spec 11: on HUD open + every 10 min).
PanelShell {
    id: win

    readonly property string moduleId: "hunter"
    contentW: 440
    contentH: Math.min(900, content.implicitHeight)
    entrance: "materialize"
    ns: "os-rise-hunter"
    name: "hunter"
    onOpenChanged: { content.leaving = false; if (open) Hunter.refresh() }

    HunterContent { id: content; anchors.fill: parent }

    Shortcut { name: "hunter"; description: "Hunter System"; onPressed: win.open = !win.open }
}
