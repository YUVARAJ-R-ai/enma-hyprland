import QtQuick
import qs.core
import qs.services.agents

// One approval per agent session for desktop actions (spec 6.2): typing, keys, clicks, closing a
// window, reading the clipboard. Super+` approves, Super+Shift+` denies; no answer means no.
Item {
    id: root

    readonly property string moduleId: "agents"
    readonly property var req: Agents.pending.length ? Agents.pending[0] : null
    readonly property bool asking: req !== null

    implicitWidth: 560
    implicitHeight: 160

    Entrance {
        anchors.fill: parent
        style: "materialize"
        shown: root.asking
        Frame { anchors.fill: parent; accent: Theme.agent }
        Column {
            x: 24; y: 18
            width: parent.width - 48
            spacing: 12
            Label { title: true; text: "THE SYSTEM ASKS"; font.pixelSize: 13; font.letterSpacing: 4; color: Theme.agent }
            Text {
                width: parent.width
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
                text: root.req ? root.req.agent + " wants to " + Agents.words(root.req) + " on your desktop." : ""
                font.family: Theme.fontData; font.pixelSize: 14; color: Theme.paper
            }
            Row {
                spacing: 8
                Chip { text: "Allow this session (Super+`)"; accent: Theme.agent; onClicked: Agents.approve() }
                Chip { text: "Deny (Super+Shift+`)"; onClicked: Agents.deny() }
            }
        }
    }
}
