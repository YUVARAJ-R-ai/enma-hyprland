import QtQuick
import qs.core

// Telemetry panel, preloaded. Super+T (os-rise:telemetry).
PanelShell {
    id: win

    readonly property string moduleId: "telemetry"
    contentW: 500
    contentH: content.implicitHeight
    entrance: "materialize"
    ns: "os-rise-telemetry"
    name: "telemetry"
    onOpenChanged: open ? content.opened() : content.closed()

    TeleContent { id: content; anchors.fill: parent }

    Shortcut { name: "telemetry"; description: "Telemetry"; onPressed: win.open = !win.open }
}
