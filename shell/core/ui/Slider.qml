import QtQuick
import ".."

// Slider, 0..1. The fill follows the value directly (no layout animation).
Item {
    id: sl

    property real value: 0
    property color accent: Theme.you
    readonly property real at: Math.max(0, Math.min(1, value))
    signal moved(real value)

    implicitWidth: 200
    implicitHeight: 28

    Plate { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 10; color: Qt.alpha(Theme.paper, 0.16) }
    Plate { anchors.verticalCenter: parent.verticalCenter; width: Math.max(10, parent.width * sl.at); height: 10; color: sl.accent }
    Rectangle { x: parent.width * sl.at - 10; anchors.verticalCenter: parent.verticalCenter; width: 20; height: 20; radius: 10; color: Theme.panel; border.color: sl.accent; border.width: 3 }
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        function at(x) { return Math.max(0, Math.min(1, x / width)) }
        onPressed: mouse => sl.moved(at(mouse.x))
        onPositionChanged: mouse => { if (pressed) sl.moved(at(mouse.x)) }
    }
}
