import QtQuick
import qs.core
import qs.services.phone

// Phone panel, preloaded. Super+P (os-rise:phone).
PanelShell {
    id: win

    readonly property string moduleId: "phone"
    contentW: 440
    contentH: content.implicitHeight
    entrance: "slash"
    ns: "os-rise-phone"
    name: "phone"
    onOpenChanged: if (open) Phone.refresh()

    PhoneContent { id: content; anchors.fill: parent }

    Shortcut { name: "phone"; description: "Phone"; onPressed: win.open = !win.open }
}
