import QtQuick
import qs.core

// An app on the drawer: its icon on a small plate of the world, or its first letter when it has none.
Item {
    id: tile

    required property var modelData
    property bool on: false
    property int plate: 78
    readonly property string icon: modelData.icon
    signal picked()
    signal menu(real x, real y)

    Plate {
        id: back
        anchors.horizontalCenter: parent.horizontalCenter
        width: tile.plate; height: tile.plate
        k: 0.8
        color: tile.icon === "" ? Theme.hot : Qt.alpha(Theme.paper, tile.on || area.containsMouse ? 0.24 : 0.11)
        border.color: tile.on ? Theme.you : Qt.alpha(Theme.paper, 0.14)
        border.width: tile.on ? 2 : 1
        scale: area.pressed ? 0.93 : tile.on || area.containsMouse ? 1.07 : 1
        Behavior on scale { NumberAnimation { duration: Theme.motion.fade; easing.type: Easing.OutCubic } }

        AppIcon { anchors.centerIn: parent; visible: tile.icon !== ""; implicitSize: Math.round(tile.plate * 0.72); source: tile.icon }
        Label { title: true; anchors.centerIn: parent; visible: tile.icon === ""; text: tile.modelData.label.charAt(0).toUpperCase(); font.pixelSize: tile.plate / 2; color: Theme.hotFg }
    }
    Label {
        anchors { top: back.bottom; topMargin: 7; left: parent.left; right: parent.right; margins: 4 }
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        text: tile.modelData.label
    }
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onPressAndHold: mouse => tile.menu(mouse.x, mouse.y)
        onClicked: mouse => mouse.button === Qt.RightButton ? tile.menu(mouse.x, mouse.y) : tile.picked()
    }
}
