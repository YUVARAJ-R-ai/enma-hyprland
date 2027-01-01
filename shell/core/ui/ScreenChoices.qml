pragma ComponentBehavior: Bound
import QtQuick
import ".."

// The ways to use a second screen, drawn: left the laptop, right the projector.
Row {
    id: r
    property var modes: []
    property string current: ""          // what is on now
    property int at: -1                  // where the keyboard is; -1: nowhere
    signal picked(string id)
    spacing: 10

    Repeater {
        model: r.modes
        Plate {
            id: card
            required property var modelData
            required property int index
            readonly property bool on: r.current === modelData.id
            readonly property color ink: on ? Theme.hotFg : Theme.paper
            width: (r.width - r.spacing * (r.modes.length - 1)) / Math.max(1, r.modes.length); height: 168
            color: on ? Theme.hot : area.containsMouse || r.at === index ? Qt.alpha(Theme.paper, .16) : Qt.alpha(Theme.paper, .07)
            border { width: r.at === index ? 2 : 0; color: on ? Theme.paper : Theme.hot }
            scale: area.pressed ? .96 : 1
            Accessible.role: Accessible.Button
            Accessible.name: modelData.label + ". " + modelData.hint
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 26; spacing: 10
                Repeater {
                    model: [["duplicate", "extend", "laptop"], ["duplicate", "extend", "projector"]]
                    Rectangle {
                        id: screen
                        required property var modelData
                        required property int index
                        readonly property bool lit: modelData.indexOf(card.modelData.id) >= 0
                        width: 54; height: 36; radius: 4
                        color: lit ? Qt.alpha(card.ink, .22) : "transparent"
                        border { width: 2; color: Qt.alpha(card.ink, lit ? 1 : .35) }
                        Label { anchors.centerIn: parent; visible: screen.lit; text: card.modelData.id === "extend" && screen.index ? "2" : "1"; weight: 700; color: card.ink }
                    }
                }
            }
            Label { y: 84; width: parent.width; horizontalAlignment: Text.AlignHCenter; text: card.modelData.label; font.pixelSize: 18; weight: 650; color: card.ink }
            Label { y: 112; x: 10; width: parent.width - 20; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; text: card.modelData.hint; font.pixelSize: 14; color: card.ink; opacity: .8 }
            MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: r.picked(card.modelData.id) }
        }
    }
}
