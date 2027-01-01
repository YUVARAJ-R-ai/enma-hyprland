import QtQuick
import qs.core
import qs.services.screens

// Opens by itself when a projector is plugged in; Super+Alt+P or the laptop's screen key at any time.
PanelShell {
    id: win

    readonly property string moduleId: "display"
    contentW: 820
    contentH: content.implicitHeight
    ns: "os-rise-display"
    name: "display"
    onOpenChanged: { if (open) { Screens.look(); content.begin() } }   // closing decides nothing: a trial goes back by itself

    DisplayContent { id: content; anchors.fill: parent; onDone: win.open = false }

    Connections {
        target: Screens
        function onArrived() { if (!Bus.locked) win.open = true }
        function onTrialChanged() { if (Screens.trial) win.open = true }   // the laptop screen may have gone: ask on the one that's left
        function onProjectorChanged() { if (!Screens.projector && !Screens.trial) win.open = false }
    }
    Component.onCompleted: if (Screens.trial) open = true                    // this window was made again on the projector
    Shortcut { name: "display"; description: "Projector and screens"; onPressed: win.open = !win.open }
}
