import QtQuick
import qs.core

// Where the song or the video is; click or drag to jump.
Item {
    id: s
    property real value: 0
    signal sought(real value)
    height: 16
    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 4; radius: 2; color: Qt.alpha(Theme.paper, .16) }
    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 4; radius: 2; color: Theme.hot; transform: Scale { xScale: Math.max(0, Math.min(1, s.value)) } }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: m => s.sought(m.x / width) }
}
