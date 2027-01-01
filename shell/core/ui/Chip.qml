import QtQuick
import ".."

// Small button. `active` fills it (the world's main button colour, or the agents' colour); hover tints it, a press dips it.
Plate {
    id: c

    property string text: ""
    property color accent: Theme.you
    property bool active: false
    readonly property bool system: Qt.colorEqual(accent, Theme.agent)
    signal clicked()

    implicitWidth: lbl.implicitWidth + 30
    implicitHeight: 34
    color: active ? (system ? Theme.agent : Theme.hot) : area.containsMouse ? Qt.alpha(accent, 0.24) : Qt.alpha(Theme.paper, 0.09)
    border.color: active || area.containsMouse ? accent : Qt.alpha(Theme.paper, 0.16)
    scale: area.pressed ? 0.95 : 1

    Label {
        id: lbl
        anchors.centerIn: parent
        width: Math.min(implicitWidth, c.width - 14)
        elide: Text.ElideRight
        text: c.text
        weight: 600
        color: c.active ? (c.system ? Theme.abyss : Theme.hotFg) : Theme.paper
    }
    MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: c.clicked() }
}
