import QtQuick
import qs.core

// A named slider in the world's own colours.
Item {
    id: lv

    property string name: ""
    property real value: 0
    property real labelWidth: 0          // several under each other: the same, so their lines start together
    property bool pick: false            // the name is a button
    signal moved(real value)
    signal picked()

    height: 26
    Words { id: t; anchors.verticalCenter: parent.verticalCenter; width: lv.labelWidth || implicitWidth; text: lv.name; font { pixelSize: 15; underline: lv.pick && word.containsMouse }
        MouseArea { id: word; anchors.fill: parent; enabled: lv.pick; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: lv.picked(); Accessible.role: Accessible.Button; Accessible.name: lv.name + ": use another output"; Accessible.ignored: !lv.pick }
    }
    Item {
        id: track
        anchors { left: t.right; leftMargin: 12; right: parent.right; verticalCenter: parent.verticalCenter }
        height: 26
        readonly property real at: Math.max(0, Math.min(1, lv.value)) * (width - 16)
        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 4; radius: 2; color: Qt.alpha(Theme.paper, .16) }
        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: track.at + 8; height: 4; radius: 2; color: Theme.hot }
        Rectangle { x: track.at; anchors.verticalCenter: parent.verticalCenter; width: 16; height: 16; radius: 8; color: Theme.hot; border { width: 2; color: Theme.hotFg } }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            function to(x) { lv.moved(Math.max(0, Math.min(1, (x - 8) / (width - 16)))) }
            onPressed: mouse => to(mouse.x)
            onPositionChanged: mouse => { if (pressed) to(mouse.x) }
            onWheel: w => lv.moved(Math.max(0, Math.min(1, lv.value + (w.angleDelta.y > 0 ? .05 : -.05))))
        }
    }
}
