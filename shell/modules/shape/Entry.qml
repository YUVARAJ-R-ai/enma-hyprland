import QtQuick
import qs.core

// One line of a list: a picture or a drawing, a title, a quieter line, and a word at the end.
Rectangle {
    id: e
    property string title: ""
    property string sub: ""
    property string tail: ""
    property string icon: ""
    property string art: ""              // a photo
    property string app: ""              // an app's icon
    property bool on: false
    property int plate: 40
    property int plateW: plate
    readonly property color ink: on ? Theme.hotFg : Theme.paper
    signal clicked()

    height: 56
    radius: Math.min(16, Theme.radius)
    color: on ? Theme.hot : area.containsMouse ? Qt.alpha(Theme.paper, .1) : "transparent"
    Accessible.role: Accessible.Button
    Accessible.name: title + (sub ? ", " + sub : "")
    Item {
        id: pic
        x: 8; anchors.verticalCenter: parent.verticalCenter
        width: e.plateW; height: e.plate
        Rectangle { anchors.fill: parent; visible: e.app === "" || e.on; radius: Math.min(8, Theme.radius); color: e.app === "" ? Qt.alpha(e.ink, .12) : Theme.hotFg }
        LineIcon { anchors.centerIn: parent; visible: e.app === "" && photo.status !== Image.Ready; size: 20; path: e.icon; color: e.ink }
        Image { id: photo; anchors.fill: parent; visible: status === Image.Ready; source: e.art; asynchronous: true; fillMode: Image.PreserveAspectCrop; sourceSize { width: 192; height: 108 } }
        AppIcon { anchors.centerIn: parent; visible: e.app !== ""; implicitSize: 34; source: e.app }
    }
    Column {
        anchors { left: pic.right; leftMargin: 12; right: last.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
        Words { width: parent.width; elide: Text.ElideRight; text: e.title; font.pixelSize: 16; heavy: 600; color: e.ink }
        Words { width: parent.width; elide: Text.ElideRight; visible: text !== ""; text: e.sub; font.pixelSize: 14; opacity: .8; color: e.ink }
    }
    Words { id: last; anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter } text: e.tail; font.pixelSize: 14; opacity: .75; color: e.ink }
    MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: e.clicked() }
}
