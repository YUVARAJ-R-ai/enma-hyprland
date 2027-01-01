import QtQuick
import qs.core
import qs.services.keys

// The key manager's panel. It looks at Zepher when it opens and lets go of everything when it closes.
PanelShell {
    id: win

    readonly property string moduleId: "keys"
    contentW: 500
    contentH: Math.min(900, content.implicitHeight)
    ns: "os-rise-keys"
    name: "keys"
    onOpenChanged: { KeyStore.open = open; content.reset() }

    KeysContent { id: content; anchors.fill: parent }

    Shortcut { name: "keys"; description: "Keys"; onPressed: win.open = !win.open }
}
