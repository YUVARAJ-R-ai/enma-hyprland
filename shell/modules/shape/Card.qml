import QtQuick
import qs.core

// One block of a page. Every card has the same ground, corners and inner margin, so the pages line up.
Rectangle {
    id: card
    property string title: ""
    property int pad: 14
    default property alias content: inside.data
    readonly property real head: title ? 26 : 0

    topLeftRadius: Theme.corners[0] * .6; topRightRadius: Theme.corners[1] * .6; bottomRightRadius: Theme.corners[2] * .6; bottomLeftRadius: Theme.corners[3] * .6
    color: Qt.alpha(Qt.tint(Theme.ink, Qt.alpha(Theme.paper, .1)), .84)   // mostly solid: a world's lines must not run through the words
    Words { x: card.pad; y: card.pad - 3; width: parent.width - 2 * card.pad; elide: Text.ElideRight; visible: card.title !== ""; text: card.title; font.pixelSize: 14; opacity: .8 }
    Item { id: inside; anchors { fill: parent; margins: card.pad; topMargin: card.pad + card.head } }
}
