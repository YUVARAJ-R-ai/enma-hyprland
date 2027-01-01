import QtQuick
import qs.core

// The drawer, preloaded and hidden; the bar's ⋯ chip opens it (only shown when something is in it).
PanelShell {
    id: win

    readonly property string moduleId: "tray"
    contentW: 300
    contentH: 160
    entrance: "slash"
    ns: "os-rise-tray"
    name: "tray"

    TrayContent { anchors.fill: parent; window: win }
}
