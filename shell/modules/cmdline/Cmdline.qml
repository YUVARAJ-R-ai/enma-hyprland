import QtQuick
import qs.core

// Variant "prompt": centred, preloaded. Super+D (os-rise:cmdline) or `qs ipc call cmdline toggle`.
PanelShell {
    id: win

    readonly property string moduleId: "cmdline"
    contentW: 760
    contentH: content.implicitHeight
    entrance: "slash"
    ns: "os-rise-cmdline"
    name: "cmdline"
    onOpenChanged: if (open) { content.reset(); content.focusField() }

    CmdContent { id: content; anchors.fill: parent; onDone: win.open = false }

    Shortcut { name: "cmdline"; description: "Command line"; onPressed: win.open = !win.open }
}
