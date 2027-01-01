import QtQuick
import Quickshell.Widgets
import qs.core

// A world as a picture, with its name in that world's own colours.
Item {
    id: card
    required property string world
    property int picture: 0
    property bool on: false
    property bool big: false
    readonly property var w: Worlds.at(world, Worlds.targetMode) || { name: "", colors: {}, corners: [12, 12, 12, 12] }
    default property alias extra: slot.data
    signal chosen()

    scale: !big && area.pressed ? 0.975 : 1
    ClippingRectangle {
        anchors.fill: parent
        radius: 16
        color: Theme.panel
        Image {
            anchors.fill: parent
            source: Worlds.pictureUrl(card.world, card.picture, "image")
            sourceSize.width: card.big ? 960 : 480
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            scale: area.containsMouse && !card.big ? 1.04 : 1
            Behavior on scale { NumberAnimation { duration: Theme.motion.snap; easing.type: Easing.OutCubic } }
        }
        MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; enabled: !card.big; cursorShape: Qt.PointingHandCursor; onClicked: card.chosen() }
        Rectangle {   // the name plate
            anchors { left: parent.left; bottom: parent.bottom; margins: card.big ? 18 : 10 }
            width: plate.implicitWidth + (card.big ? 36 : 26)
            height: card.big ? 58 : 38
            radius: Math.min(card.w.radius || 0, height / 2)
            color: card.w.colors.panel || Theme.panel
            border.color: card.w.colors.accent || Theme.line
            Row {
                id: plate
                anchors.centerIn: parent
                spacing: 10
                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 10; height: 10; radius: 5; color: card.w.colors.you || Theme.you }
                MenuText { anchors.verticalCenter: parent.verticalCenter; text: card.w.name; font.pixelSize: card.big ? 24 : 16; weight: 600; color: card.w.colors.paper || Theme.paper }
            }
        }
        Row { id: slot; anchors { right: parent.right; bottom: parent.bottom; margins: 18 } spacing: 10 }
    }
    Rectangle { anchors.fill: parent; radius: 16; color: "transparent"; border.width: card.on || area.containsMouse && !card.big ? 2 : 0; border.color: Theme.accent }
}
