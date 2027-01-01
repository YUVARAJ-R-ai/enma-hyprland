import QtQuick
import qs.core

// Storage manager, preloaded. Super+B, the dock, or a click on a disk warning.
PanelShell {
    id: win

    readonly property string moduleId: "storehouse"
    contentW: 1120
    contentH: 780
    entrance: "slash"
    ns: "os-rise-storehouse"
    name: "storehouse"
    onOpenChanged: open ? content.opened() : content.closed()

    StoreContent { id: content; anchors.fill: parent }

    Shortcut { name: "storehouse"; description: "Storage"; onPressed: win.open = !win.open }
}
