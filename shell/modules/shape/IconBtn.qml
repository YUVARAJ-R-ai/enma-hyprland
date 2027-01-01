import QtQuick
import qs.core

// A square button with a line drawing. main: filled. on: chosen or switched on.
Rectangle {
    id: b
    property string icon: ""
    property string name: ""
    property bool main: false
    property bool on: false
    property int size: 40
    signal clicked()

    width: size; height: size
    radius: Math.min(size / 2, Theme.radius)
    color: main || on ? Theme.hot : Qt.alpha(Theme.paper, area.containsMouse ? .17 : 0)
    opacity: enabled ? 1 : .35
    scale: area.pressed ? .93 : 1
    Accessible.role: Accessible.Button
    Accessible.name: name
    LineIcon { anchors.centerIn: parent; size: b.size * .5; path: b.icon; color: b.main || b.on ? Theme.hotFg : Theme.paper }
    MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: b.clicked() }
}
