import QtQuick
import Quickshell
import qs.core
import qs.services.phone

// Phone link (spec 8): KDE Connect daemon + scrcpy, drawn by the cockpit. Notifications, SMS and
// calls arrive as ravens (with replies); clipboard sync and media control run in the daemon.
Item {
    id: root

    readonly property string moduleId: "phone"
    readonly property var opts: (Settings.module(moduleId) || { options: {} }).options
    readonly property var dev: Phone.device

    implicitHeight: body.implicitHeight + 48

    Frame { anchors.fill: parent; accent: Theme.you }
    Column {
        id: body
        x: 26; y: 22
        width: parent.width - 52
        spacing: 14
        PanelTitle { width: parent.width; glyph: "話"; text: "Phone" }
        Label {
            width: parent.width
            wrapMode: Text.Wrap
            text: !Phone.available ? "No phone linked. KDE Connect isn't installed yet (it comes with OS Rise patch 08); pair the phone after that."
                : root.dev ? root.dev.name + " · in reach" : (Phone.lastSeen ? "Out of reach" : "No paired phone in reach.")
            font.pixelSize: 17; color: root.dev ? Theme.paper : Theme.muted
        }
        Flow {
            width: parent.width
            spacing: 6
            visible: root.dev !== null
            Chip { text: "Ring"; onClicked: Phone.ring() }
            Chip { text: "Ping"; onClicked: Phone.ping() }
            Chip { text: "Send clipboard"; onClicked: Phone.shareText(Quickshell.clipboardText) }
            Chip { text: "Phone screen"; onClicked: Phone.mirror() }
        }
        Label { width: parent.width; wrapMode: Text.Wrap; visible: root.dev !== null; text: "Send a file: type “phone send <path>” in the command line."; font.pixelSize: 15; color: Theme.muted }
        Rectangle { width: parent.width; height: 1; color: Theme.line }
        Label { text: (root.opts.lockWhenAway !== false ? "Locks when the phone leaves (" + (root.opts.awaySeconds || 30) + " s)." : "Lock when away: off.") + (root.opts.unlockNear === true ? " Unlocks when it's near." : ""); width: parent.width; wrapMode: Text.Wrap; font.pixelSize: 15; color: Theme.muted }
        Chip { text: "Refresh"; onClicked: Phone.refresh() }
    }
}
