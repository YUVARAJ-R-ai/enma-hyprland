import QtQuick
import qs.core

// One large row: a title, a quieter line under it, and room for a control at the right.
Rectangle {
    id: r
    property string title: ""
    property string sub: ""
    property bool pressable: false
    property bool chosen: false
    property color subColor: Theme.muted
    default property alias trailing: slot.data
    signal clicked()

    width: parent ? parent.width : 400
    height: Math.max(64, words.implicitHeight + 24)
    radius: Math.min(Theme.radius, 16)
    color: chosen ? Qt.alpha(Theme.you, 0.2) : pressable && area.containsMouse ? Qt.alpha(Theme.paper, 0.09) : Qt.alpha(Theme.paper, 0.045)
    scale: pressable && area.pressed ? 0.985 : 1

    MouseArea { id: area; anchors.fill: parent; enabled: r.pressable; hoverEnabled: true; cursorShape: r.pressable ? Qt.PointingHandCursor : Qt.ArrowCursor; onClicked: r.clicked() }
    Column {
        id: words
        anchors { left: parent.left; leftMargin: 20; verticalCenter: parent.verticalCenter }
        width: r.width - 40 - slot.width - (slot.width ? 20 : 0)
        spacing: 2
        MenuText { width: parent.width; text: r.title }
        MenuText { width: parent.width; visible: r.sub !== ""; text: r.sub; font.pixelSize: 14; weight: 450; color: r.subColor; wrapMode: Text.Wrap; maximumLineCount: 3 }
    }
    Row {
        id: slot
        anchors { right: parent.right; rightMargin: 20; verticalCenter: parent.verticalCenter }
        spacing: 14
    }
}
