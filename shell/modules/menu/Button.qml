import QtQuick
import qs.core

// A main button that reads on any picture.
Rectangle {
    id: b
    property string text: ""
    property bool quiet: false
    signal clicked()
    implicitWidth: lbl.implicitWidth + 40
    implicitHeight: 44
    radius: Math.min(Theme.radius, 22)
    color: quiet ? Theme.panel : Theme.hot
    border.color: quiet ? Theme.line : Theme.hot
    scale: area.pressed ? 0.95 : 1
    MenuText { id: lbl; anchors.centerIn: parent; text: b.text; font.pixelSize: 16; weight: 600; color: b.quiet ? Theme.paper : Theme.hotFg }
    Rectangle { anchors.fill: parent; radius: b.radius; color: b.quiet ? Theme.paper : Theme.hotFg; opacity: area.containsMouse ? 0.12 : 0 }
    MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: b.clicked() }
}
